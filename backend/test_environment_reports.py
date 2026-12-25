import base64
import json
import tempfile
import threading
import unittest
from http.server import ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from server import ApiError, Database, Handler
from environment_reports import Evidence
from test_moderation import valid_listing, PHOTO


class EnvironmentTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.api = Database(Path(self.temp.name) / 'test.sqlite3')
        self.owner = self.register('0912345678', 'Chủ tin')
        self.reporter = self.register('0987654321', 'Người phản ánh')
        self.admin = self.register('0900000000', 'Quản trị')
        with self.api.connect() as db:
            db.execute("UPDATE users SET role='admin' WHERE id=?", (self.admin['user']['id'],))
        self.call('PUT', '/listings/room-1', {'listing': valid_listing()}, self.owner)
        self.call('POST', '/admin/review', {'ownerId': self.owner['user']['id'], 'listingId': 'room-1', 'revision': 1, 'action': 'approve'}, self.admin)
        self.room_id = self.owner['user']['id'] + ':room-1'
        self.body = {'roomId': self.room_id, 'clientId': 'e1', 'categories': ['noise', 'security'],
                     'severity': 'noticeable', 'description': 'Khu vực thường xuyên có tiếng ồn sau 23 giờ.',
                     'observedAt': 'Sau 23h', 'anonymous': True, 'evidence': [{'kind': 'image', 'data': PHOTO}]}

    def tearDown(self):
        self.temp.cleanup()

    def register(self, phone, name):
        code = self.api.handle('POST', '/auth/code', {'phone': phone, 'purpose': 'register'})
        return self.api.handle('POST', '/auth/register', {'name': name, 'phone': phone, 'password': 'password123', 'challenge': code['challenge'], 'code': code['developmentCode']})

    def call(self, method, path, body=None, who=None):
        return self.api.handle(method, path, body or {}, (who or self.reporter)['token'])

    def send(self, body=None):
        return self.call('POST', '/environment-reports', body or self.body)['report']

    def review(self, report, action='approve', feedback='', who=None):
        return self.call('POST', '/admin/environment-review', {'reportId': report['id'], 'revision': report['revision'], 'action': action, 'feedback': feedback}, who or self.admin)

    def public(self):
        return self.api.handle('GET', '/environment/public/' + self.room_id, {})

    def current(self):
        return self.call('GET', '/environment-reports')['reports'][0]

    def test_pending_reports_are_private_and_approval_adds_public_warning_with_anonymity(self):
        report = self.send()
        self.assertEqual(report['status'], 'pending')
        self.assertEqual(self.public()['reports'], [])
        self.assertEqual(self.api.handle('GET', '/rooms', {})['rooms'][0]['environment']['count'], 0)
        self.review(report)
        notices = self.call('GET', '/notifications')['notifications']
        self.assertTrue(any(item['kind'] == 'environment' and item['targetId'] == report['id']
                            for item in notices))
        public = self.public()
        self.assertEqual(public['summary']['count'], 1)
        self.assertEqual(public['summary']['severity'], 'noticeable')
        self.assertEqual(public['reports'][0]['authorName'], 'Người gửi ẩn danh')
        serialized = json.dumps(public)
        for private in ('reporterId', 'reporterName', 'evidence', 'feedback', self.reporter['user']['id'], '0987654321'):
            self.assertNotIn(private, serialized)
        admin = self.call('GET', '/admin/environment-reports', who=self.admin)['reports'][0]
        self.assertEqual(admin['reporterName'], 'Người phản ánh')
        self.assertEqual(self.api.handle('GET', '/rooms', {})['rooms'][0]['environment']['count'], 1)

    def test_room_owner_cannot_read_someone_elses_pending_report_or_evidence(self):
        report = self.send()
        self.assertEqual(self.call('GET', '/environment-reports', who=self.owner)['reports'], [])
        with self.assertRaises(ApiError) as error:
            self.call('GET', '/environment-reports/' + report['id'] + '/evidence/0', who=self.owner)
        self.assertEqual(error.exception.status, 403)
        for who in (self.reporter, self.admin):
            media = self.call('GET', '/environment-reports/' + report['id'] + '/evidence/0', who=who)
            self.assertIsInstance(media, Evidence)
            self.assertEqual(media.data, base64.b64decode(PHOTO))
        with self.assertRaises(ApiError):
            self.review(report, who=self.owner)

    def test_more_evidence_resubmission_reuses_attachments_and_is_safe_to_retry(self):
        report = self.send()
        with self.assertRaises(ApiError):
            self.review(report, 'needsEvidence', '')
        self.review(report, 'needsEvidence', 'Bổ sung thời gian và ảnh thực tế.')
        current = self.current()
        body = {**self.body, 'clientId': 'update1', 'revision': current['revision'], 'description': 'Bổ sung ghi nhận tiếng ồn liên tục trong ba đêm.', 'evidence': [{'existingIndex': 0}]}
        updated = self.call('PUT', '/environment-reports/' + report['id'], body)['report']
        self.assertEqual(updated['status'], 'pending')
        self.assertEqual(updated['feedback'], '')
        retry = self.call('PUT', '/environment-reports/' + report['id'], body)['report']
        self.assertEqual(retry['revision'], updated['revision'])
        self.assertEqual(len(updated['evidence']), 1)
        with self.assertRaises(ApiError):
            self.call('PUT', '/environment-reports/' + report['id'], {**body, 'clientId': 'old-revision'})
        self.review(updated)
        self.assertEqual(self.public()['reports'][0]['description'], body['description'])

    def test_retraction_removes_warning_and_records_audit_history(self):
        report = self.send()
        self.review(report)
        self.review(self.current(), 'reject', 'Minh chứng không phù hợp; gỡ để kiểm tra lại.')
        self.assertEqual(self.public()['summary']['count'], 0)
        self.assertEqual(self.public()['reports'], [])
        self.assertEqual(self.api.handle('GET', '/rooms', {})['rooms'][0]['environment']['count'], 0)
        with self.api.connect() as db:
            self.assertEqual(db.execute('SELECT COUNT(*) FROM environment_reviews').fetchone()[0], 2)

    def test_stale_decisions_and_non_admin_review_do_not_override_report(self):
        report = self.send()
        self.review(report, 'needsEvidence', 'Cần ảnh bổ sung.')
        with self.assertRaises(ApiError) as error:
            self.review(report)
        self.assertEqual(error.exception.status, 409)
        with self.assertRaises(ApiError):
            self.call('GET', '/admin/environment-reports', who=self.owner)
        current = self.current()
        with self.assertRaises(ApiError):
            self.call('PUT', '/environment-reports/' + report['id'], {**self.body, 'clientId': 'admin-edit', 'revision': current['revision']}, self.admin)
        self.assertEqual(self.current()['status'], 'needsEvidence')

    def test_validation_limits_and_retry_ids(self):
        for patch in ({'categories': []}, {'categories': ['unknown']}, {'severity': []}, {'description': 'Ngắn'}, {'anonymous': 'yes'}, {'evidence': [{'kind': 'image', 'data': 'bm90IGFuIGltYWdl'}]}, {'evidence': [{'kind': 'image', 'data': PHOTO}] * 6}, {'evidence': [{'existingIndex': 0}]}):
            with self.assertRaises(ApiError):
                self.send({**self.body, **patch})
        report = self.send()
        self.assertEqual(self.send()['id'], report['id'])
        with self.assertRaises(ApiError):
            self.send({**self.body, 'description': 'Nội dung hoàn toàn khác nhưng dùng cùng mã gửi.'})

    def test_public_name_is_only_exposed_when_selected_and_maximum_severity_is_recomputed(self):
        self.review(self.send())
        second = self.send({**self.body, 'clientId': 'e2', 'severity': 'serious', 'anonymous': False})
        self.review(second)
        self.assertEqual(self.public()['summary']['severity'], 'serious')
        self.assertTrue(any(item['authorName'] == 'Người phản ánh' for item in self.public()['reports']))
        latest = self.current()
        self.review(latest, 'needsEvidence', 'Cần xác minh bổ sung.')
        self.assertEqual(self.public()['summary']['count'], 1)
        self.assertEqual(self.public()['summary']['severity'], 'noticeable')

    def test_http_media_is_authenticated_and_supports_video_range_requests(self):
        video = b'\x00\x00\x00\x18ftypmp42' + b'0' * 100
        report = self.send({**self.body, 'evidence': [{'kind': 'video', 'data': base64.b64encode(video).decode()}]})
        server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        server.database = self.api
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        url = f'http://127.0.0.1:{server.server_port}/environment-reports/{report["id"]}/evidence/0'
        try:
            for token in (None, self.owner['token']):
                with self.assertRaises(HTTPError) as error:
                    urlopen(Request(url, headers={'Authorization': 'Bearer ' + token} if token else {}), timeout=10)
                self.assertIn(error.exception.code, (401, 403))
            headers = {'Authorization': 'Bearer ' + self.admin['token'], 'Range': 'bytes=4-11'}
            with urlopen(Request(url, headers=headers), timeout=10) as result:
                self.assertEqual(result.status, 206)
                self.assertEqual(result.headers['Content-Type'], 'video/mp4')
                self.assertEqual(result.read(), video[4:12])
                self.assertEqual(result.headers['Content-Range'], f'bytes 4-11/{len(video)}')
            with self.assertRaises(HTTPError) as error:
                urlopen(Request(url, headers={**headers, 'Range': 'bytes=99999-'}), timeout=10)
            self.assertEqual(error.exception.code, 416)
        finally:
            server.shutdown(); server.server_close(); worker.join()


if __name__ == '__main__':
    unittest.main()
