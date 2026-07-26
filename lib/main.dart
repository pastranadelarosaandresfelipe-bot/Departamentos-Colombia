import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main(List<String> args) {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Explora Colombia",
      home: PantallaLista(),
    );
  }
}

// Ancho máximo del contenido, para que en navegadores de escritorio
// (ventanas anchas) la app no se estire y se vea sobredimensionada.
// En pantallas angostas (celular) simplemente ocupa todo el ancho
// disponible, igual que antes.
const double ANCHO_MAXIMO_CONTENIDO = 480;

// Envuelve cualquier body en un contenedor centrado con ancho máximo.
Widget _contenidoLimitado(Widget hijo) {
  return Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: ANCHO_MAXIMO_CONTENIDO),
      child: hijo,
    ),
  );
}

// =====================================================
// MODELO DEPARTAMENTO
// =====================================================

class Departamento {
  final int id;
  final String nombre;
  final String capital;
  final int municipios;
  final String descripcion;
  final int regionId;

  Departamento({
    required this.id,
    required this.nombre,
    required this.capital,
    required this.municipios,
    required this.descripcion,
    required this.regionId,
  });

  factory Departamento.fromJson(Map<String, dynamic> json) {
    return Departamento(
      id: json["id"] ?? 0,
      nombre: json["name"] ?? "",
      capital: json["cityCapital"] != null
          ? (json["cityCapital"]["name"] ?? "")
          : "",
      municipios: json["municipalities"] ?? 0,
      descripcion: json["description"] ?? "",
      regionId: json["regionId"] ?? 0,
    );
  }
}

const Map<int, String> nombresRegion = {
  1: "Caribe",
  2: "Pacífica",
  3: "Orinoquía",
  4: "Amazonia",
  5: "Andina",
  6: "Insular",
};

// Paleta de colores por región, para dar variedad a la cuadrícula
const Map<int, List<Color>> coloresPorRegion = {
  1: [Color(0xFFFAECE7), Color(0xFFD85A30)], // Caribe - coral
  2: [Color(0xFFE6F1FB), Color(0xFF378ADD)], // Pacífica - azul
  3: [Color(0xFFEAF3DE), Color(0xFF639922)], // Orinoquía - verde
  4: [Color(0xFFFAEEDA), Color(0xFFBA7517)], // Amazonia - ámbar
  5: [Color(0xFFEEEDFE), Color(0xFF534AB7)], // Andina - morado
  6: [Color(0xFFFBEAF0), Color(0xFFD4537E)], // Insular - rosa
};

// =====================================================
// SERVICIOS (llamadas a las 3 APIs)
// =====================================================

class ServicioDatos {
  static const String apiKeyClima = "ab03f85822c986649f50bcd1a1cfb259";

  static Future<List<Departamento>> obtenerDepartamentos() async {
    final url = Uri.parse("https://api-colombia.com/api/v1/Department");
    final respuesta = await http.get(url);

    if (respuesta.statusCode == 200) {
      final List datos = jsonDecode(respuesta.body);
      final lista = datos.map((d) => Departamento.fromJson(d)).toList();
      lista.sort((a, b) => a.nombre.compareTo(b.nombre));
      return lista;
    } else {
      throw Exception("No se pudieron cargar los departamentos");
    }
  }

  static Future<Map<String, dynamic>> obtenerClima(String ciudad) async {
    final nombreLimpio = ciudad.replaceAll("D.C.", "").trim();
    final url = Uri.parse(
      "https://api.openweathermap.org/data/2.5/weather?q=${Uri.encodeComponent(nombreLimpio)},co&appid=$apiKeyClima&units=metric",
    );

    final respuesta = await http.get(url);

    if (respuesta.statusCode == 200) {
      final datos = jsonDecode(respuesta.body);
      return {
        "temperatura": datos["main"]["temp"],
        "humedad": datos["main"]["humidity"],
      };
    } else {
      throw Exception("Clima no disponible");
    }
  }

  // Algunos nombres de departamento (ej. "Santander") apuntan en Wikipedia
  // a una página de desambiguación en vez de al artículo del departamento.
  // Por eso se intenta con varios títulos candidatos, en orden, y se
  // descarta cualquier resultado que sea una desambiguación o que venga
  // sin texto.
  static Future<String?> obtenerResumenWikipedia(
      String nombreDepartamento) async {
    final candidatos = [
      nombreDepartamento,
      "$nombreDepartamento (Colombia)",
      "Departamento de $nombreDepartamento",
    ];

    for (final candidato in candidatos) {
      try {
        final url = Uri.parse(
          "https://es.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(candidato.replaceAll(' ', '_'))}",
        );

        final respuesta = await http.get(url);

        if (respuesta.statusCode == 200) {
          final datos = jsonDecode(respuesta.body);
          final tipo = datos["type"];
          final extracto = datos["extract"];

          final esValido = tipo != "disambiguation" &&
              extracto != null &&
              extracto.toString().trim().isNotEmpty;

          if (esValido) {
            return extracto;
          }
        }
      } catch (error) {
        print(error);
      }
    }
    return null;
  }
}

// =====================================================
// PANTALLA LISTA (cuadrícula 2x2)
// =====================================================

class PantallaLista extends StatefulWidget {
  const PantallaLista({Key? key}) : super(key: key);

  @override
  State<PantallaLista> createState() => _PantallaListaState();
}

class _PantallaListaState extends State<PantallaLista> {
  List<Departamento> departamentos = [];
  bool cargando = true;
  bool error = false;

  @override
  void initState() {
    super.initState();
    cargarDepartamentos();
  }

  Future<void> cargarDepartamentos() async {
    try {
      final lista = await ServicioDatos.obtenerDepartamentos();
      setState(() {
        departamentos = lista;
        cargando = false;
      });
    } catch (e) {
      setState(() {
        error = true;
        cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF4F7FA),
      appBar: AppBar(
        title: Text("Explora Colombia"),
        centerTitle: true,
        backgroundColor: Colors.blueAccent,
      ),
      body: _contenidoLimitado(
        cargando
            ? Center(child: CircularProgressIndicator())
            : error
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.wifi_off, size: 48, color: Colors.grey),
                          SizedBox(height: 12),
                          Text(
                            "No se pudo conectar. Verifique su conexión e intente de nuevo.",
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () {
                              setState(() {
                                cargando = true;
                                error = false;
                              });
                              cargarDepartamentos();
                            },
                            child: Text("Reintentar"),
                          ),
                        ],
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: EdgeInsets.all(16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.05,
                    ),
                    itemCount: departamentos.length,
                    itemBuilder: (context, index) {
                      final dep = departamentos[index];
                      final colores = coloresPorRegion[dep.regionId] ??
                          [Colors.grey.shade100, Colors.grey];

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  PantallaDetalle(departamento: dep),
                            ),
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [colores[0], Colors.white],
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          padding: EdgeInsets.all(12),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.location_city,
                                size: 26,
                                color: colores[1],
                              ),
                              SizedBox(height: 8),
                              Text(
                                dep.nombre,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                dep.capital,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

// =====================================================
// PANTALLA DETALLE (banner con degradado)
// =====================================================

class PantallaDetalle extends StatefulWidget {
  final Departamento departamento;

  const PantallaDetalle({Key? key, required this.departamento})
      : super(key: key);

  @override
  State<PantallaDetalle> createState() => _PantallaDetalleState();
}

class _PantallaDetalleState extends State<PantallaDetalle> {
  bool cargandoClima = true;
  String temperatura = "--";
  String humedad = "--";

  bool cargandoHistoria = true;
  String historia = "";

  @override
  void initState() {
    super.initState();
    cargarClima();
    cargarHistoria();
  }

  Future<void> cargarClima() async {
    try {
      final datos =
          await ServicioDatos.obtenerClima(widget.departamento.capital);
      setState(() {
        temperatura = "${datos["temperatura"].toStringAsFixed(1)} °C";
        humedad = "${datos["humedad"]} %";
        cargandoClima = false;
      });
    } catch (e) {
      setState(() {
        temperatura = "N/D";
        humedad = "N/D";
        cargandoClima = false;
      });
    }
  }

  Future<void> cargarHistoria() async {
    final resumen = await ServicioDatos.obtenerResumenWikipedia(
      widget.departamento.nombre,
    );

    setState(() {
      historia = (resumen != null && resumen.trim().isNotEmpty)
          ? resumen
          : widget.departamento.descripcion;
      cargandoHistoria = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dep = widget.departamento;
    final region = nombresRegion[dep.regionId] ?? "Colombia";
    final colores =
        coloresPorRegion[dep.regionId] ?? [Colors.grey.shade100, Colors.grey];

    return Scaffold(
      backgroundColor: Color(0xFFF4F7FA),
      body: _contenidoLimitado(
        SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // =========================================
              // BANNER CON DEGRADADO
              // =========================================
              Container(
                padding: EdgeInsets.fromLTRB(20, 50, 20, 24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [colores[0], Color(0xFFF4F7FA)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Icon(Icons.arrow_back, color: colores[1]),
                    ),
                    SizedBox(height: 14),
                    Text(
                      "Región $region",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colores[1],
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      dep.nombre,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        Icon(Icons.thermostat, size: 20, color: colores[1]),
                        SizedBox(width: 6),
                        Text(
                          cargandoClima ? "Cargando..." : temperatura,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 20),
                        Icon(Icons.water_drop, size: 20, color: colores[1]),
                        SizedBox(width: 6),
                        Text(
                          cargandoClima ? "..." : humedad,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // =========================================
              // TARJETAS DE DATOS
              // =========================================
              Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Capital",
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  dep.capital,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Ciudades",
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  dep.municipios.toString(),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20),
                    Text(
                      "Historia",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 8),
                    cargandoHistoria
                        ? Center(child: CircularProgressIndicator())
                        : Text(
                            historia.isNotEmpty
                                ? historia
                                : "No hay información disponible para este departamento.",
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.6,
                              color: Colors.grey[800],
                            ),
                          ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
