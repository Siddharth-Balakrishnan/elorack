export '../../features/vault/vault_screen.dart' show VaultScreen;
import 'package:flutter/material.dart';
import '../../features/vault/vault_screen.dart';

/// Backwards-compatible route target delegating to Obsidian Studio [VaultScreen].
class VaultExplorerScreen extends StatelessWidget {
  const VaultExplorerScreen({super.key});

  @override
  Widget build(BuildContext context) => const VaultScreen();
}
