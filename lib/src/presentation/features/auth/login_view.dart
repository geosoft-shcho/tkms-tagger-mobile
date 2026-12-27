import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../../core/themes/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/bound_text_box.dart';
import '../../core/widgets/icon_action.dart';
import '../../core/widgets/orientation_guard.dart';
import '../../core/widgets/simulation_menu.dart';
import '../../core/widgets/surface_card.dart';
import 'login_view_model.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  static const double _MAX_WIDTH = 400;
  static const double _LOGO_SIZE = 72;

  /// 개발 중에는 샘플 계정을 채워 둔다.
  final TextEditingController _idController = TextEditingController(text: kDebugMode ? 'engineer01' : '');
  final TextEditingController _passwordController = TextEditingController(text: kDebugMode ? 'tagger2026' : '');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    OrientationGuard.applyDefault(isPhone: context.isPhone);
  }

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() => context
      .read<LoginViewModel>()
      .didTapLogin(loginId: _idController.text, password: _passwordController.text);

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<LoginViewModel>();
    final form = AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.GAP_L,
        children: _buildFields(context, viewModel),
      ),
    );
    return ColoredBox(
      color: context.isPhone ? context.palette.surface : context.palette.canvas,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSizes.GAP_XL) +
                EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _MAX_WIDTH),
              child: context.isPhone
                  ? form
                  : SurfaceCard(padding: const EdgeInsets.all(AppSizes.GAP_XL), child: form),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildFields(BuildContext context, LoginViewModel viewModel) => [
        _buildBrand(context),
        Text(viewModel.isRelogin ? '다시 로그인' : '로그인', style: context.typography.subtitle),
        LabeledField(
          label: '아이디',
          child: AppTextBox(
            controller: _idController,
            semanticsLabel: '아이디',
            autofillHints: const [AutofillHints.username],
          ),
        ),
        LabeledField(
          label: '비밀번호',
          child: AppTextBox(
            controller: _passwordController,
            semanticsLabel: '비밀번호',
            isObscured: !viewModel.isPasswordVisible,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) => _handleLogin(),
            suffix: IconAction(
              icon: viewModel.isPasswordVisible ? FluentIcons.hide3 : FluentIcons.red_eye,
              name: viewModel.isPasswordVisible ? '비밀번호 숨기기' : '비밀번호 보기',
              isOn: viewModel.isPasswordVisible,
              hasFill: false,
              onPressed: viewModel.didTapShowPassword,
            ),
          ),
        ),
        if (viewModel.errorMessage != null)
          Semantics(
            liveRegion: true,
            child: Row(
              spacing: AppSizes.GAP_S,
              children: [
                Icon(FluentIcons.warning, color: context.palette.recording, size: AppSizes.ICON_S),
                Expanded(
                  child: Text(
                    viewModel.errorMessage!,
                    style: context.typography.body!.copyWith(color: context.palette.recording),
                  ),
                ),
              ],
            ),
          ),
        PrimaryButton(
          label: viewModel.isLoggingIn ? '확인하는 중' : '로그인',
          onPressed: viewModel.isLoggingIn ? null : _handleLogin,
        ),
        Text(
          '로그아웃할 때까지 로그인이 유지됩니다.${kDebugMode ? '\n샘플 계정이 채워져 있습니다.' : ''}',
          textAlign: TextAlign.center,
          style: context.typography.caption,
        ),
        if (kDebugMode) const SimulationMenu(),
      ];

  Widget _buildBrand(BuildContext context) => Column(
        spacing: AppSizes.GAP_XS,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.RADIUS_L),
            child: Image.asset(
              'assets/logo/app_icon.png',
              width: _LOGO_SIZE,
              height: _LOGO_SIZE,
              cacheWidth: 288,
              semanticLabel: 'TKMS Tagger 로고',
            ),
          ),
          const SizedBox(height: AppSizes.GAP_S),
          Text('TKMS Tagger', style: context.typography.title),
          Text('명장의 노하우를 기록합니다', textAlign: TextAlign.center, style: context.typography.caption),
          const SizedBox(height: AppSizes.GAP_L),
        ],
      );
}
