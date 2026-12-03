import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/custom_button.dart';
import 'auto_engine.dart';
import 'auto_rule.dart';

/// « À toi de réserver » (réservation assistée) : le club n'est ni sur Playtomic ni sur Anybuddy, l'app ne peut pas
/// réserver à ta place. Tout est prêt : le site de réservation du club, l'appel, ou un message déjà rédigé (SMS,
/// WhatsApp, e-mail). Une fois réservé, « C'est réservé » note la partie et pose les rappels.
class AssistedBookingScreen extends StatefulWidget {
  final AutoRule rule;
  final DateTime day;
  const AssistedBookingScreen({super.key, required this.rule, required this.day});

  /// Numéro au format international sans « + » pour WhatsApp (France par défaut pour un 0X…).
  static String whatsappNumber(String phone) {
    final d = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (d.startsWith('+')) return d.substring(1);
    if (d.startsWith('00')) return d.substring(2);
    if (d.startsWith('0') && d.length == 10) return '33${d.substring(1)}';
    return d;
  }

  static Uri smsUri(String phone, String body) =>
      Uri(scheme: 'sms', path: phone.replaceAll(' ', ''), query: 'body=${Uri.encodeComponent(body)}');

  static Uri mailUri(String email, String subject, String body) => Uri(
        scheme: 'mailto',
        path: email,
        query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
      );

  @override
  State<AssistedBookingScreen> createState() => _AssistedBookingScreenState();
}

class _AssistedBookingScreenState extends State<AssistedBookingScreen> {
  late final TextEditingController _message = TextEditingController(text: widget.rule.requestMessage(widget.day));

  AutoRule get rule => widget.rule;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _launch(Uri uri) async {
    final ok = await canLaunchUrl(uri) && await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible d\'ouvrir cette action sur ce téléphone.')));
    }
  }

  Future<void> _booked() async {
    final picked = await showTimePicker(
      context: context,
      helpText: 'À quelle heure est ta partie ?',
      initialTime: TimeOfDay(hour: rule.timeFrom ~/ 60, minute: rule.timeFrom % 60),
    );
    if (picked == null || !mounted) return;
    final d = widget.day;
    final start = DateTime(d.year, d.month, d.day, picked.hour, picked.minute);
    final duration = rule.durations.isNotEmpty ? rule.durations.first : 90;
    await AutoBookingEngine.instance.assistedBooked(rule, start, duration);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Partie notée : ${DateFormat("EEE d MMM 'à' HH:mm", 'fr_FR').format(start)}. Rappels posés.'),
      backgroundColor: AppColors.secondary,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final phone = rule.contactPhone, url = rule.contactUrl, email = rule.contactEmail;
    final day = DateFormat('EEEE d MMMM', 'fr_FR').format(widget.day);
    final duration = rule.durations.isNotEmpty ? ' · ${rule.durations.first} min' : '';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('À toi de réserver')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Text(rule.clubName, style: AppTextStyles.h5),
          const SizedBox(height: 4),
          Text('${day[0].toUpperCase()}${day.substring(1)} · entre ${AutoRule.hhmm(rule.timeFrom)} et '
              '${AutoRule.hhmm(rule.timeTo)}$duration',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          Text(
            'Ce club n\'est ni sur Playtomic ni sur Anybuddy : PadelUp ne peut pas réserver à ta place. '
            'Tout est prêt pour que tu le fasses en quelques secondes.',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          if (url.isNotEmpty)
            _action(Icons.open_in_new, 'Réserver sur le site du club', Uri.tryParse(url)?.host ?? url, () {
              final u = Uri.tryParse(url);
              if (u != null) _launch(u);
            }, primary: true),
          if (phone.isNotEmpty) ...[
            _action(Icons.call, 'Appeler le club', phone, () => _launch(Uri(scheme: 'tel', path: phone.replaceAll(' ', ''))),
                primary: url.isEmpty),
            _action(Icons.sms_outlined, 'Envoyer le message par SMS', phone, () => _launch(AssistedBookingScreen.smsUri(phone, _message.text))),
            _action(Icons.chat_outlined, 'Envoyer le message sur WhatsApp', 'Si le club l\'utilise',
                () => _launch(Uri.https('wa.me', '/${AssistedBookingScreen.whatsappNumber(phone)}', {'text': _message.text}))),
          ],
          if (email.isNotEmpty)
            _action(Icons.mail_outline, 'Envoyer le message par e-mail', email,
                () => _launch(AssistedBookingScreen.mailUri(email, 'Réservation padel · $day', _message.text))),
          if (url.isEmpty && phone.isEmpty && email.isEmpty)
            Text('Aucun moyen de contacter ce club n\'est connu. Indique sur sa fiche comment on réserve : '
                'ça servira à toi et aux autres joueurs.',
                style: AppTextStyles.bodyMedium),
          const SizedBox(height: 20),
          Text('Message pour le club', style: AppTextStyles.labelLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _message,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              suffixIcon: IconButton(
                tooltip: 'Copier',
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _message.text));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message copié.')));
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          CustomButton(text: 'C\'est réservé', onPressed: _booked),
          const SizedBox(height: 8),
          CustomButton(text: 'Pas cette fois', type: ButtonType.text, onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String title, String subtitle, VoidCallback onTap, {bool primary = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: primary ? AppColors.primaryBlue : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: primary ? null : Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Icon(icon, color: primary ? Colors.white : AppColors.primaryBlue),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: AppTextStyles.labelLarge.copyWith(color: primary ? Colors.white : AppColors.textPrimary)),
                      if (subtitle.isNotEmpty)
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(color: primary ? Colors.white70 : AppColors.textSecondary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: primary ? Colors.white : AppColors.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
