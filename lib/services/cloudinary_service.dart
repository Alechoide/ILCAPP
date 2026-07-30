import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';

class CloudinaryService {
  static const String cloudName = 'qlm5yxvc';
  static const String uploadPreset = 'subir_fotos';

  static Future<String?> subirImagenACloudinary(File imageFile) async {
    final url = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');

    try {
      var request = http.MultipartRequest('POST', url)
        ..fields['upload_preset'] = uploadPreset
        ..files.add(await http.MultipartFile.fromPath('file', imageFile.path));

      var response = await request.send();

      if (response.statusCode == 200) {
        var responseData = await response.stream.bytesToString();
        var jsonData = json.decode(responseData);
        
        return jsonData['secure_url']; 
      } else {
        print('Error en Cloudinary: ${response.statusCode}');
      }
    } catch (e) {
      print('Excepción al subir imagen: $e');
    }
    return null;
  }
}