import 'dart:convert';

import 'package:flutter/material.dart';

import '../../models/auth/staff_account.dart';

class StaffAvatar extends StatelessWidget {
  const StaffAvatar({super.key, required this.account, this.radius = 16});

  final StaffAccount account;
  final double radius;

  @override
  Widget build(BuildContext context) {
    ImageProvider? image;
    if (account.hasPhoto) {
      try {
        image = MemoryImage(base64Decode(account.photoBase64));
      } catch (_) {
        image = null;
      }
    }
    final label = account.fullName.trim().isNotEmpty
        ? account.fullName.trim()
        : account.username.trim();
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFEAF3EF),
      backgroundImage: image,
      child: image != null
          ? null
          : label.isEmpty
          ? Icon(
              Icons.person_outline,
              size: radius,
              color: const Color(0xFF176455),
            )
          : Text(
              label.characters.first.toUpperCase(),
              style: TextStyle(
                fontSize: radius * 0.8,
                color: const Color(0xFF176455),
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
