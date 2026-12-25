import 'dart:async';

import '../kit.dart';
import '../design_system.dart';

import '../../state/auth_store.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.store});
  final AuthStore store;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final phone = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final code = TextEditingController();
  String mode = 'login';
  bool hidden = true;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.store.resendAt != null) setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    for (final c in [phone, password, name, code]) {
      c.dispose();
    }
    super.dispose();
  }

  String get phoneValue => phone.text.replaceAll(RegExp(r'\s'), '');
  String get purpose => mode == 'register' ? 'register' : 'reset';

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    final store = widget.store;
    final success = switch (mode) {
      'register' => await store.register(
        name.text.trim(),
        phoneValue,
        password.text,
        code.text.trim(),
      ),
      'reset' => await store.resetPassword(
        phoneValue,
        password.text,
        code.text.trim(),
      ),
      _ => await store.login(phoneValue, password.text),
    };
    if (!mounted || !success) return;
    if (mode == 'reset') {
      password.clear();
      code.clear();
      setState(() => mode = 'login');
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Đã đổi mật khẩu. Hãy đăng nhập lại.')),
      );
    } else {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final store = widget.store;
      final remaining =
          store.resendAt?.difference(DateTime.now()).inSeconds ?? 0;
      final title = switch (mode) {
        'register' => 'Tạo tài khoản',
        'reset' => 'Quên mật khẩu',
        _ => 'Đăng nhập',
      };
      return PopScope(
        canPop: !store.busy,
        child: AppPage(
          appBar: AppHeader(title: Text(title)),
          body: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.softOrange,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Chỗ ở mới.\nKhởi đầu mới.',
                        style: TextStyle(
                          fontSize: 30,
                          height: 1.15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.8,
                        ),
                      ),
                      SizedBox(height: 14),
                      Text(
                        'Lưu phòng yêu thích, hẹn xem và trò chuyện cùng người đăng.',
                        style: TextStyle(fontSize: 13, height: 1.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                if (mode == 'register') ...[
                  AppFormField(
                    controller: name,
                    enabled: !store.busy,
                    decoration: const AppInput(labelText: 'Họ tên'),
                    validator: (v) => (v?.trim().length ?? 0) < 2
                        ? 'Nhập họ tên từ 2 ký tự.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                ],
                AppFormField(
                  controller: phone,
                  enabled: !store.busy,
                  keyboardType: TextInputType.phone,
                  decoration: const AppInput(labelText: 'Số điện thoại'),
                  onChanged: (_) => setState(() {}),
                  validator: (_) => RegExp(r'^0\d{9}$').hasMatch(phoneValue)
                      ? null
                      : 'Nhập 10 chữ số, bắt đầu bằng 0.',
                ),
                const SizedBox(height: 16),
                AppFormField(
                  controller: password,
                  enabled: !store.busy,
                  obscureText: hidden,
                  decoration: AppInput(
                    labelText: mode == 'reset' ? 'Mật khẩu mới' : 'Mật khẩu',
                    suffixIcon: AppIconButton(
                      tooltip: hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(
                        hidden
                            ? AppIcons.visibilityOutlined
                            : AppIcons.visibilityOffOutlined,
                      ),
                    ),
                  ),
                  validator: (v) => (v?.length ?? 0) < 8
                      ? 'Mật khẩu cần ít nhất 8 ký tự.'
                      : null,
                ),
                if (mode != 'login') ...[
                  const SizedBox(height: 16),
                  AppOutlineButton(
                    onPressed: store.busy || remaining > 0
                        ? null
                        : () async {
                            if (!RegExp(r'^0\d{9}$').hasMatch(phoneValue)) {
                              form.currentState!.validate();
                              return;
                            }
                            await store.requestCode(phoneValue, purpose);
                          },
                    child: Text(
                      remaining > 0
                          ? 'Gửi lại mã sau ${remaining + 1}s'
                          : 'Gửi mã xác minh',
                    ),
                  ),
                  if (store.developmentCode != null &&
                      store.hasChallenge(phoneValue, purpose))
                    Text(
                      'Chế độ thử nghiệm: mã ${store.developmentCode}. Chưa gửi SMS thực tế.',
                      style: const TextStyle(color: AppPalette.brown),
                    ),
                  const SizedBox(height: 12),
                  AppFormField(
                    controller: code,
                    enabled: !store.busy,
                    keyboardType: TextInputType.number,
                    decoration: const AppInput(
                      labelText: 'Mã xác minh 6 chữ số',
                    ),
                    validator: (v) => !store.hasChallenge(phoneValue, purpose)
                        ? 'Hãy lấy mã cho số điện thoại này.'
                        : RegExp(r'^\d{6}$').hasMatch(v ?? '')
                        ? null
                        : 'Nhập mã gồm 6 chữ số.',
                  ),
                ],
                const SizedBox(height: 16),
                if (store.error != null)
                  Text(
                    store.error!,
                    style: TextStyle(
                      color: AppTheme.of(context).colorScheme.error,
                    ),
                    semanticsLabel: store.error,
                  ),
                const SizedBox(height: 12),
                AppButton(
                  onPressed: store.busy ? null : submit,
                  child: store.busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: AppSpinner(strokeWidth: 2),
                        )
                      : Text(title),
                ),
                AppTextButton(
                  onPressed: store.busy
                      ? null
                      : () => setState(() {
                          mode = mode == 'register' ? 'login' : 'register';
                          code.clear();
                        }),
                  child: Text(
                    mode == 'register'
                        ? 'Đã có tài khoản? Đăng nhập'
                        : 'Chưa có tài khoản? Đăng ký',
                  ),
                ),
                if (mode != 'reset')
                  AppTextButton(
                    onPressed: store.busy
                        ? null
                        : () => setState(() {
                            mode = 'reset';
                            code.clear();
                          }),
                    child: const Text('Quên mật khẩu?'),
                  ),
                AppTextButton(
                  onPressed: store.busy
                      ? null
                      : () => Navigator.pop(context, false),
                  child: const Text('Tiếp tục khám phá'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
