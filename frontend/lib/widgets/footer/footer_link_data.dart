import 'package:flutter/material.dart';
import '../../config/links.dart';

class FooterLinkItem {
  final String label;
  final String? route;
  final String? externalUrl;
  final IconData? icon;

  const FooterLinkItem({
    required this.label,
    this.route,
    this.externalUrl,
    this.icon,
  });
}

class FooterLinkData {
  FooterLinkData._();

  /// Public entry points only. The landing page never exposes authenticated
  /// features (dashboard, vehicle registry, vehicle registration).
  static List<FooterLinkItem> getProductLinks() {
    return const [
      FooterLinkItem(
        label: 'Sign in',
        route: '/login',
        icon: Icons.login_rounded,
      ),
      FooterLinkItem(
        label: 'Create account',
        route: '/register',
        icon: Icons.person_add_alt_1_outlined,
      ),
      FooterLinkItem(
        label: 'Fleet overview',
        externalUrl: ProjectLinks.aboutUrl,
        icon: Icons.dashboard_outlined,
      ),
    ];
  }

  // Shipped features are listed as informational labels: the public footer
  // never exposes authenticated routes.
  static const List<FooterLinkItem> featureLinks = [
    FooterLinkItem(
      label: 'Documents & Expiry',
      icon: Icons.document_scanner_outlined,
    ),
    FooterLinkItem(
      label: 'Maintenance History',
      icon: Icons.car_repair_outlined,
    ),
    FooterLinkItem(
      label: 'Driver Assignment',
      icon: Icons.badge_outlined,
    ),
  ];

  static const List<FooterLinkItem> resourceLinks = [
    FooterLinkItem(
      label: 'About this project',
      externalUrl: ProjectLinks.aboutUrl,
      icon: Icons.info_outline,
    ),
    FooterLinkItem(
      label: 'GitHub Repository',
      externalUrl: ProjectLinks.githubUrl,
      icon: Icons.code_rounded,
    ),
  ];
}
