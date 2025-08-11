import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';

class TeamMember extends StatelessWidget {
  const TeamMember({required this.totalMember, required this.onPressedAdd, super.key});

  final int totalMember;
  final Function() onPressedAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text("Team Member ($totalMember)", style: TextStyle(fontWeight: FontWeight.w600)),

        const Spacer(),
        IconButton(onPressed: onPressedAdd, icon: const Icon(EvaIcons.plus), tooltip: "add member"),
      ],
    );
  }
}
