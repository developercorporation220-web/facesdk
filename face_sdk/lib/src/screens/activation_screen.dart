import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/serial_validator.dart';
import '../widgets/sdk_theme.dart';

/// Layar aktivasi di HP: pengguna memasukkan serial number satu kali. Serial harus valid
/// dan sama dengan [expectedSerial] (serial di FaceSdkConfig). Mengembalikan true bila berhasil.
class ActivationScreen extends StatefulWidget {
  const ActivationScreen({super.key, required this.expectedSerial});

  final String expectedSerial;

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final _controller = TextEditingController();
  bool _wrong = false, _busy = false;

  Future<void> _submit() async {
    setState(() => _busy = true);
    final serial = _controller.text;
    if (SerialValidator.isValid(serial) && SerialValidator.same(serial, widget.expectedSerial)) {
      await SerialValidator.save(serial);
      if (mounted) Navigator.pop(context, true);
    } else if (mounted) {
      setState(() {
        _wrong = true;
        _busy = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: sdkDarkTheme(context),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context, false)),
          title: const Text('Aktivasi Face SDK'),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                const Icon(Icons.vpn_key_outlined, size: 72, color: SdkColors.blue),
                const SizedBox(height: 24),
                const Text(
                  'Masukkan serial number Anda',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Serial number hanya perlu dimasukkan satu kali.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: SdkColors.textMuted),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _controller,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                  onChanged: (_) => _wrong ? setState(() => _wrong = false) : null,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: 'Masukkan serial number anda di sini',
                    filled: true,
                    fillColor: SdkColors.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _wrong ? SdkColors.red : Colors.white24),
                    ),
                  ),
                ),
                if (_wrong)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Serial number anda salah',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: SdkColors.red, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(onPressed: _busy ? null : _submit, child: const Text('AKTIFKAN')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
