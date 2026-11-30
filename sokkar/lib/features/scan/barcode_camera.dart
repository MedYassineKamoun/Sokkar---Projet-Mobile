import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Lecture d'un code-barres par la caméra (F5).
///
/// Ouvert en plein écran depuis le cadre de visée, et refermé dès qu'un code
/// est lu : la caméra ne tourne que le temps du scan, pas en permanence
/// derrière l'écran de recherche.
///
/// Renvoie le code lu, ou `null` si le patient renonce.
class BarcodeCameraPage extends StatefulWidget {
  const BarcodeCameraPage({super.key});

  /// Ouvre l'écran et rend le code lu, ou `null`.
  static Future<String?> ouvrir(BuildContext context) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const BarcodeCameraPage()),
    );
  }

  @override
  State<BarcodeCameraPage> createState() => _BarcodeCameraPageState();
}

class _BarcodeCameraPageState extends State<BarcodeCameraPage> {
  /// Les formats des produits de supermarché, et rien d'autre.
  ///
  /// Restreindre accélère la détection et évite qu'un QR code traînant dans
  /// le champ soit lu à la place de l'étiquette.
  static const _formats = <BarcodeFormat>[
    BarcodeFormat.ean13,
    BarcodeFormat.ean8,
    BarcodeFormat.upcA,
    BarcodeFormat.upcE,
  ];

  final _controller = MobileScannerController(
    formats: _formats,
    // Un seul résultat par code : sans cela le flux répète la même valeur
    // dix fois par seconde et l'écran se referme plusieurs fois.
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  /// Empêche un second `pop` si deux lectures arrivent dans la même frame.
  bool _rendu = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_rendu) {
      return;
    }
    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      // La base d'Open Food Facts est indexée par des codes numériques.
      if (code != null && RegExp(r'^\d{6,}$').hasMatch(code)) {
        _rendu = true;
        Navigator.of(context).pop(code);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _CameraIndisponible(error: error),
            // La visée et la consigne passent par `overlayBuilder` : il ne
            // dessine que si l'aperçu tourne. Empilées dans le `Stack`,
            // elles se superposaient à l'écran d'erreur et le rendaient
            // illisible — « Cadrez le code-barres » par-dessus « Caméra
            // indisponible ».
            overlayBuilder: (context, _) => const _Visee(),
            fit: BoxFit.cover,
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: <Widget>[
                    _BoutonRond(
                      icone: LucideIcons.x,
                      libelle: 'Fermer',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Spacer(),
                    // La torche n'existe pas partout ; un échec ne doit
                    // pas interrompre le scan.
                    _BoutonRond(
                      icone: LucideIcons.zap,
                      libelle: 'Éclairer',
                      onTap: () async {
                        try {
                          await _controller.toggleTorch();
                        } on Exception {
                          // Sans torche, on scanne quand même.
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ce qui s'affiche quand la caméra ne s'ouvre pas.
///
/// Le cas le plus courant pendant le développement n'est pas une panne : le
/// navigateur refuse la caméra hors contexte sécurisé. Le dire évite de
/// chercher un défaut qui n'existe pas.
class _CameraIndisponible extends StatelessWidget {
  const _CameraIndisponible({required this.error});

  final MobileScannerException error;

  String get _raison {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'L’accès à la caméra a été refusé. Autorisez-le dans les '
            'réglages, puis revenez ici.';
      case MobileScannerErrorCode.unsupported:
        return 'Cet appareil ou ce navigateur ne sait pas lire un '
            'code-barres par la caméra.';
      default:
        if (kIsWeb) {
          return 'Dans un navigateur, la caméra ne s’ouvre qu’en HTTPS (ou '
              'sur localhost). Sur une adresse http://… elle reste fermée, '
              'quelle que soit l’autorisation accordée.';
        }
        return 'La caméra n’a pas pu démarrer.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.navy,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(LucideIcons.cameraOff, color: Colors.white70, size: 44),
          const SizedBox(height: 18),
          const Text(
            'Caméra indisponible',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _raison,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 15),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: AppTheme.confirmButton,
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Saisir le code à la main'),
          ),
        ],
      ),
    );
  }
}

/// Le cadre de visée et la consigne, posés par-dessus l'aperçu.
class _Visee extends StatelessWidget {
  const _Visee();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Stack(
        children: <Widget>[
          Center(
            child: SizedBox(
              width: 262,
              height: 162,
              child: CustomPaint(painter: _ViseePainter()),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: Text(
                  'Cadrez le code-barres du produit',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    shadows: <Shadow>[
                      Shadow(blurRadius: 8, color: Colors.black54),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViseePainter extends CustomPainter {
  const _ViseePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final trait = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const c = 30.0; // longueur des équerres
    final w = size.width;
    final h = size.height;

    for (final coin in <List<Offset>>[
      const <Offset>[Offset(0, c), Offset.zero, Offset(c, 0)],
      <Offset>[Offset(w - c, 0), Offset(w, 0), Offset(w, c)],
      <Offset>[Offset(w, h - c), Offset(w, h), Offset(w - c, h)],
      <Offset>[Offset(c, h), Offset(0, h), Offset(0, h - c)],
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(coin[0].dx, coin[0].dy)
          ..lineTo(coin[1].dx, coin[1].dy)
          ..lineTo(coin[2].dx, coin[2].dy),
        trait,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BoutonRond extends StatelessWidget {
  const _BoutonRond({
    required this.icone,
    required this.libelle,
    required this.onTap,
  });

  final IconData icone;
  final String libelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: libelle,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            shape: BoxShape.circle,
          ),
          child: Icon(icone, color: Colors.white, size: 21),
        ),
      ),
    );
  }
}
