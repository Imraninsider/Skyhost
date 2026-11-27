import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: Icon(Icons.support_agent_rounded, size: 100, color: Colors.blue),
            ),
            const SizedBox(height: 32),
            const Text(
              'Get in touch with us',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'We are here to help you manage your property effortlessly. Reach out for any technical issues or feature requests.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            Card(
              child: ListTile(
                leading: const Icon(Icons.email_outlined, color: Colors.blue),
                title: const Text('Email Support'),
                subtitle: const Text('skyvaana@gmail.com'),
                onTap: () => launchUrl(Uri.parse('mailto:skyvaana@gmail.com')),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.phone_outlined, color: Colors.green),
                title: const Text('Call Support'),
                subtitle: const Text('+91 8515014790'),
                onTap: () => launchUrl(Uri.parse('tel:+918515014790')),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.chat_outlined, color: Colors.teal),
                title: const Text('WhatsApp Support'),
                subtitle: const Text('Chat with us directly'),
                onTap: () => launchUrl(Uri.parse('https://wa.me/918515014790')),
              ),
            ),
            const Spacer(),
            const Center(
              child: Text(
                'Version 1.0.0 (SkyHost)',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
