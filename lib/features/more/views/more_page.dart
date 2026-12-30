import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      // Who is signed in, from the account the backend returned. The session
      // is real and saved on this device, so it is named here rather than
      // described as temporary local state.
      ListenableBuilder(
        listenable: demoAuth,
        builder: (context, _) => ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(
            demoAuth.name.trim().isEmpty ? 'Signed in' : demoAuth.name,
            maxLines: 1,
          ),
          subtitle: Text(
            demoAuth.email.trim().isEmpty
                ? 'Signed in on this device until you log out.'
                : demoAuth.email,
          ),
        ),
      ),
      const ListTile(
        leading: Icon(Icons.info_outline),
        title: Text('About this prototype'),
        subtitle: Text(
          'Neutral wireframes for team development. No real authentication, tracking, or payments.',
        ),
      ),
      ListTile(
        leading: const Icon(Icons.child_care_outlined),
        title: const Text('My children', maxLines: 1),
        subtitle: const Text('Add, edit or remove a child'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.children),
      ),
      ListTile(
        leading: const Icon(Icons.chat_bubble_outline),
        title: const Text('Help & support', maxLines: 1),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.support),
      ),
      const SizedBox(height: 24),
      OutlinedButton.icon(
        onPressed: () async {
          // Read the router before awaiting: signing out now also asks the
          // backend to revoke this device's refresh token, and the context
          // must not be used across that gap.
          final router = GoRouter.of(context);
          await demoAuth.signOut();
          router.go(AppRoutes.welcome);
        },
        icon: const Icon(Icons.logout),
        label: const Text('Log out'),
      ),
    ],
  );
}
