import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

// Sul web i cookie di sessione viaggiano solo con le credenziali attive.
http.Client makeClient() => BrowserClient()..withCredentials = true;
