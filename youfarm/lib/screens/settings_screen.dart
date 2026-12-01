import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../providers/notifier_scope.dart';
import '../providers/settings_provider.dart';
import '../widgets/custom_button.dart';

/// Configurações do aplicativo: tema, notificações e informações do app.
///
/// As escolhas valem na hora e ficam salvas neste aparelho (veja
/// [SettingsProvider]); o tema é aplicado ao app inteiro.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = NotifierScope.of<SettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
        children: [
          _Section(
            icon: Icons.palette_outlined,
            title: 'Aparência',
            child: _ThemeSelector(settings: settings),
          ),
          const SizedBox(height: 12),
          _Section(
            icon: Icons.notifications_outlined,
            title: 'Notificações',
            child: _NotificationsList(settings: settings),
          ),
          const SizedBox(height: 12),
          const _Section(
            icon: Icons.info_outline,
            title: 'Sobre o aplicativo',
            child: _AboutInfo(),
          ),
        ],
      ),
    );
  }
}

/// Card branco com cabeçalho (ícone + título) e o conteúdo da seção.
class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.child});

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.cardBorder,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primaryLight,
                child: Icon(icon, size: 18, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 10),
              Text(title, style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

// ------------------------------ Aparência ------------------------------

class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector({required this.settings});

  final SettingsProvider settings;

  static String _description(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'Segue a aparência definida no seu aparelho.';
      case ThemeMode.light:
        return 'Fundo verde claro, como no design original.';
      case ThemeMode.dark:
        return 'Fundo verde profundo, mais confortável à noite. Os cartões continuam claros.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<ThemeMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment<ThemeMode>(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto, size: 18),
              label: Text('Sistema'),
            ),
            ButtonSegment<ThemeMode>(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode_outlined, size: 18),
              label: Text('Claro'),
            ),
            ButtonSegment<ThemeMode>(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode_outlined, size: 18),
              label: Text('Escuro'),
            ),
          ],
          selected: {settings.themeMode},
          onSelectionChanged: (selection) => settings.setThemeMode(selection.first),
          style: SegmentedButton.styleFrom(
            backgroundColor: AppColors.card,
            foregroundColor: AppColors.primaryDeep,
            selectedBackgroundColor: AppColors.primaryDeep,
            selectedForegroundColor: AppColors.textOnPrimary,
            side: const BorderSide(color: AppColors.divider),
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 10),
        Text(_description(settings.themeMode), style: theme.bodyMedium),
      ],
    );
  }
}

// ------------------------------ Notificações ------------------------------

class _NotificationsList extends StatelessWidget {
  const _NotificationsList({required this.settings});

  final SettingsProvider settings;

  static const List<_KindInfo> _kinds = [
    _KindInfo(
      NotificationKind.vacinacao,
      Icons.vaccines_outlined,
      'Vacinações',
      'Doses perto de vencer',
    ),
    _KindInfo(
      NotificationKind.colheita,
      Icons.grass,
      'Colheitas',
      'Plantios com colheita próxima',
    ),
    _KindInfo(
      NotificationKind.estoque,
      Icons.inventory_2_outlined,
      'Estoque',
      'Itens abaixo do mínimo',
    ),
    _KindInfo(
      NotificationKind.financeiro,
      Icons.paid_outlined,
      'Resumo financeiro',
      'Receitas e gastos da semana',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final enabled = settings.notificationsEnabled;
    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.notifications_active_outlined, color: AppColors.primaryDark),
          title: const Text('Receber notificações'),
          subtitle: const Text('Chave geral para todos os alertas'),
          value: enabled,
          onChanged: settings.setNotificationsEnabled,
        ),
        const Divider(height: 1),
        for (final kind in _kinds)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(
              kind.icon,
              color: enabled ? AppColors.primaryDark : AppColors.textHint,
            ),
            title: Text(kind.title),
            subtitle: Text(kind.subtitle),
            value: settings.isKindEnabled(kind.kind),
            // Com a chave geral desligada, os tipos ficam travados (e apagados).
            onChanged: enabled ? (value) => settings.setKindEnabled(kind.kind, value) : null,
          ),
      ],
    );
  }
}

class _KindInfo {
  const _KindInfo(this.kind, this.icon, this.title, this.subtitle);

  final NotificationKind kind;
  final IconData icon;
  final String title;
  final String subtitle;
}

// ------------------------------ Sobre ------------------------------

class _AboutInfo extends StatelessWidget {
  const _AboutInfo();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _AboutRow(label: 'Aplicativo', value: AppConfig.appName),
        const SizedBox(height: 10),
        const _AboutRow(label: 'Versão', value: AppConfig.appVersion),
        const SizedBox(height: 10),
        _AboutRow(label: 'Servidor', value: AppConfig.apiHost),
        const SizedBox(height: 16),
        CustomButton(
          label: 'Licenças de código aberto',
          icon: Icons.description_outlined,
          variant: CustomButtonVariant.outlined,
          onPressed: () => showLicensePage(
            context: context,
            applicationName: AppConfig.appName,
            applicationVersion: AppConfig.appVersion,
            applicationLegalese: '© ${DateTime.now().year} ${AppConfig.appName}',
          ),
        ),
      ],
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: theme.bodyMedium),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: theme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
