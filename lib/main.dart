// import 'package:flutter/material.dart';
// import 'login_page.dart';
// import 'users_page.dart';
// import 'chat_page.dart';

// void main() {
//   runApp(const MyApp());
// }

// class MyApp extends StatelessWidget {
//   const MyApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       title: 'Chat App',
//       theme: ThemeData(primarySwatch: Colors.blue),
//       initialRoute: '/login',
//       routes: {
//         '/login': (_) => const LoginPage(),
//         '/users': (_) => const UsersPage(),
//         '/chat': (_) => const ChatPage(),
//       },
//     );
//   }
// }

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

const baseUrl = 'http://192.168.100.7:8000/api'; // GANTI ke IP backend kamu

Future<String?> getToken() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('token');
}

Future<void> saveToken(String token) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('token', token);
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chat App',
      debugShowCheckedModeBanner: false,
      home: const LoginPage(),
    );
  }
}

/// ===============================================================
/// LOGIN PAGE
/// ===============================================================
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  Future<void> login() async {
    final res = await http.post(
      Uri.parse('$baseUrl/login'),
      body: {'email': emailCtrl.text, 'password': passCtrl.text},
    );
    final data = jsonDecode(res.body);
    if (res.statusCode == 200) {
      await saveToken(data['token']);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => UsersPage(user: data['user'])),
      );
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Login gagal')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'Email')),
          TextField(
              controller: passCtrl,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: login, child: const Text('Login')),
        ]),
      ),
    );
  }
}

/// ===============================================================
/// USERS PAGE
/// ===============================================================
class UsersPage extends StatefulWidget {
  final Map user;
  const UsersPage({super.key, required this.user});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  List users = [];

  Future<void> loadUsers() async {
    final token = await getToken();
    final res = await http.get(
      Uri.parse('$baseUrl/users'),
      headers: {'Authorization': 'Bearer $token'},
    );
    setState(() {
      users = jsonDecode(res.body);
    });
  }

  @override
  void initState() {
    super.initState();
    loadUsers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Users')),
      body: ListView(
        children:
            users.where((u) => u['id'] != widget.user['id']).map<Widget>((u) {
          return ListTile(
            title: Text(u['name']),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      ChatPage(receiver: u, currentUser: widget.user)),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// ===============================================================
/// CHAT PAGE
/// ===============================================================
class ChatPage extends StatefulWidget {
  final Map receiver;
  final Map currentUser;
  const ChatPage(
      {super.key, required this.receiver, required this.currentUser});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final msgCtrl = TextEditingController();
  List messages = [];
  Timer? timer;

  Future<void> loadMessages() async {
    final token = await getToken();
    final res = await http.get(
      Uri.parse('$baseUrl/messages/${widget.receiver['id']}'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 200) {
      setState(() {
        messages = jsonDecode(res.body);
      });
    }
  }

  Future<void> sendMessage() async {
    final token = await getToken();
    final res = await http.post(
      Uri.parse('$baseUrl/messages'),
      headers: {'Authorization': 'Bearer $token'},
      body: {'to': '${widget.receiver['id']}', 'message': msgCtrl.text},
    );
    if (res.statusCode == 200) {
      msgCtrl.clear();
      await loadMessages();
    }
  }

  @override
  void initState() {
    super.initState();
    loadMessages();
    timer = Timer.periodic(const Duration(seconds: 3),
        (_) => loadMessages()); // polling tiap 3 detik
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Chat dengan ${widget.receiver['name']}')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: messages
                  .map((m) => ListTile(
                        title: Text(m['content']),
                        subtitle: Text(m['sender_id'].toString()),
                      ))
                  .toList(),
            ),
          ),
          Row(
            children: [
              Expanded(
                  child: TextField(
                      controller: msgCtrl,
                      decoration:
                          const InputDecoration(hintText: 'Tulis pesan'))),
              IconButton(onPressed: sendMessage, icon: const Icon(Icons.send)),
            ],
          ),
        ],
      ),
    );
  }
}
