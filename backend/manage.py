"""Local administrator setup. Never grant admin through registration input."""
import argparse
from pathlib import Path
import secrets

from server import DEFAULT_DB, Database


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--db', default=DEFAULT_DB)
    commands = parser.add_subparsers(dest='command', required=True)
    grant = commands.add_parser('grant-admin', help='Promote an existing registered account')
    grant.add_argument('--phone', required=True)
    commands.add_parser('demo-admin', help='Create a separate local demo admin with a random password')
    args = parser.parse_args()
    api = Database(args.db)
    with api.connect() as db:
        if args.command == 'grant-admin':
            account = db.execute('SELECT id,account_status FROM users WHERE phone=?', (args.phone,)).fetchone()
            if not account:
                parser.error('Account not found. Register it in the app first.')
            if account['account_status'] != 'active':
                parser.error('Unlock this account in the administrator screen before granting administrator access.')
            db.execute("UPDATE users SET role='admin' WHERE phone=?", (args.phone,))
            print('Admin granted. Sign out and sign in again to show the review screen.')
        else:
            phone = '0900000000'
            if db.execute('SELECT id FROM users WHERE phone=?', (phone,)).fetchone():
                print('Demo account already exists. Existing credentials were preserved.')
                return
            password, salt = secrets.token_urlsafe(15), secrets.token_hex(16)
            db.execute('INSERT INTO users (id,name,phone,salt,password,role) VALUES (?,?,?,?,?,?)',
                       (secrets.token_hex(16), 'Quản trị thử nghiệm', phone, salt, api.password(password, salt), 'admin'))
            destination = Path(args.db).with_name('demo-admin.txt')
            destination.write_text(f'Tài khoản quản trị cục bộ\nSố điện thoại: {phone}\nMật khẩu: {password}\nChỉ dùng cho backend phát triển trên máy này.\n', encoding='utf-8')
            print(f'Demo admin credentials written to {destination}.')


if __name__ == '__main__':
    main()
