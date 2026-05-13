import 'package:flutter/material.dart';
import 'package:math_expressions/math_expressions.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  runApp(const VoiceCalculatorApp());
}

class VoiceCalculatorApp extends StatelessWidget {
  const VoiceCalculatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Voice Calculator',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B0F1A),
        primaryColor: Colors.purple,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

/* -------------------- HOME -------------------- */

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int index = 0;

  final List<Map<String, String>> history = [];

  Widget _pageForIndex(int i) {
    switch (i) {
      case 0:
        return VoicePage(
          onSave: (expr, result) {
            setState(() {
              history.add({'expr': expr, 'result': result});
            });
          },
        );
      case 1:
        return KeypadPage(
          onSave: (expr, result) {
            setState(() {
              history.add({'expr': expr, 'result': result});
            });
          },
        );
      case 2:
        return HistoryPage(
          history: history,
          onClear: () {
            setState(() => history.clear());
          },
        );
      default:
        return VoicePage(
          onSave: (expr, result) {
            setState(() {
              history.add({'expr': expr, 'result': result});
            });
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pageForIndex(index),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: index,
        onTap: (i) => setState(() => index = i),
        backgroundColor: const Color(0xFF0B0F1A),
        selectedItemColor: Colors.purple,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.mic), label: "Voice"),
          BottomNavigationBarItem(icon: Icon(Icons.grid_3x3), label: "Keypad"),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: "History"),
        ],
      ),
    );
  }
}

/* -------------------- VOICE / SPEECH MATH -------------------- */

String _evaluateMathExpr(String expression) {
  if (expression.isEmpty) return '';
  final exp = expression.replaceAll('×', '*').replaceAll('÷', '/');
  try {
    final p = Parser();
    final ex = p.parse(exp);
    final eval = ex.evaluate(EvaluationType.REAL, ContextModel());
    return eval.toString();
  } catch (_) {
    return 'Error';
  }
}

bool _isVoiceClearCommand(String raw) {
  final t = raw.toLowerCase().trim().replaceAll(RegExp(r'[.?!,]'), '');
  if (t.isEmpty) return false;
  return RegExp(r'^(please\s+)?(clear|reset|erase)(\s+it)?$').hasMatch(t) ||
      (t.split(RegExp(r'\s+')).length <= 2 &&
          RegExp(r'^(clear|reset|erase)$').hasMatch(t.split(RegExp(r'\s+')).first));
}

const Map<String, int> _units = {
  'zero': 0,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
};

const Map<String, int> _teens = {
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
};

const Map<String, int> _tensW = {
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

int? _englishWordsToInt(List<String> words) {
  words = words.where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return null;

  if (words.length == 1) {
    final w = words[0];
    if (_units.containsKey(w)) return _units[w];
    if (_teens.containsKey(w)) return _teens[w];
    if (_tensW.containsKey(w)) return _tensW[w];
    return int.tryParse(w);
  }

  if (words.length == 2) {
    final a = words[0], b = words[1];
    if (a == 'point' || b == 'point') return null;
    if (_tensW.containsKey(a) && _units.containsKey(b)) return _tensW[a]! + _units[b]!;
    if (_tensW.containsKey(a) && b == 'zero') return _tensW[a];
    if (a == 'one' && b == 'hundred') return 100;
  }

  if (words.length == 3 && words[1] == 'hundred') {
    final h = _units[words[0]] ?? _teens[words[0]] ?? _tensW[words[0]];
    if (h != null && words[2] == 'zero') return h * 100;
  }

  return null;
}

double? _parseNumberPhrase(String phrase) {
  phrase = phrase.trim().toLowerCase();
  if (phrase.isEmpty) return null;
  if (RegExp(r'^[\d.]+$').hasMatch(phrase)) return double.tryParse(phrase);

  final parts = phrase.split(RegExp(r'\s+'));
  final point = parts.indexOf('point');
  if (point != -1) {
    final whole = parts.sublist(0, point);
    final frac = parts.sublist(point + 1);
    final wi = _englishWordsToInt(whole);
    if (wi == null) return null;
    final sb = StringBuffer('$wi.');
    for (final w in frac) {
      final d = _units[w];
      if (d == null) return null;
      sb.write(d);
    }
    return double.tryParse(sb.toString());
  }

  final asInt = _englishWordsToInt(parts);
  return asInt?.toDouble();
}

String? _spokenPhraseToMathExpr(String input) {
  var s = input.toLowerCase().trim();
  s = s.replaceAll(RegExp(r'[,?!]'), ' ');
  s = s.replaceAll(
    RegExp(
      r'\b(what is|calculate|how much is|equals?|the answer is|tell me)\b',
    ),
    ' ',
  );
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.isEmpty) return null;

  s = s.replaceAllMapped(
    RegExp(r'square\s+root\s+of\s+(.+?)(?=\s+(plus|minus|times|multiply|divided|divide|over)\b|$)'),
    (m) {
      final inner = m.group(1)!.trim();
      final n = _parseNumberPhrase(inner);
      return n != null ? 'sqrt($n)' : inner;
    },
  );

  s = s.replaceAll(RegExp(r'\bmultiplied\s+by\b'), ' * ');
  s = s.replaceAll(RegExp(r'\bdivided\s+by\b'), ' / ');
  s = s.replaceAll(RegExp(r'\bmultiply\s+by\b'), ' * ');
  s = s.replaceAll(RegExp(r'\bdivide\s+by\b'), ' / ');
  s = s.replaceAll(RegExp(r'\bmultiply\b'), ' * ');
  s = s.replaceAll(RegExp(r'\bdivide\b'), ' / ');
  s = s.replaceAll(RegExp(r'\bplus\b'), ' + ');
  s = s.replaceAll(RegExp(r'\bminus\b'), ' - ');
  s = s.replaceAll(RegExp(r'\bsubtract\b'), ' - ');
  s = s.replaceAll(RegExp(r'\btimes\b'), ' * ');
  s = s.replaceAll(RegExp(r'\bover\b'), ' / ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();

  final pieces = s.split(RegExp(r'([+\-*/()])'));
  final out = StringBuffer();
  for (final piece in pieces) {
    final p = piece.trim();
    if (p.isEmpty) continue;
    if (p.length == 1 && '+-*/()'.contains(p)) {
      out.write(p);
      continue;
    }
    if (RegExp(r'^sqrt\([\d.]+\)$').hasMatch(p.replaceAll(' ', ''))) {
      out.write(p.replaceAll(' ', ''));
      continue;
    }
    if (RegExp(r'^[\d.]+$').hasMatch(p)) {
      out.write(p);
      continue;
    }
    final n = _parseNumberPhrase(p);
    if (n != null) {
      out.write(n == n.roundToDouble() ? n.toInt().toString() : n.toString());
    } else {
      out.write(p);
    }
  }

  var expr = out.toString().replaceAll(RegExp(r'\s+'), '');
  expr = expr.replaceAll('x', '*');
  if (expr.isEmpty) return null;
  return expr;
}

/* -------------------- VOICE SCREEN -------------------- */

class VoicePage extends StatefulWidget {
  final void Function(String expr, String result)? onSave;
  const VoicePage({super.key, this.onSave});

  @override
  State<VoicePage> createState() => _VoicePageState();
}

class _VoicePageState extends State<VoicePage> {
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _speechReady = false;
  bool _listening = false;
  String _heard = '';
  String _expression = '';
  String _result = '';
  String _status = 'Tap the mic and speak';

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    final ok = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) setState(() => _listening = false);
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _listening = false;
            _status = e.errorMsg;
          });
        }
      },
    );
    if (!mounted) return;
    setState(() {
      _speechReady = ok;
      if (!ok) _status = 'Speech recognition is not available on this device';
    });
  }

  Future<void> _toggleListen() async {
    if (!_speechReady) {
      await _initSpeech();
      if (!_speechReady) return;
    }

    if (_listening) {
      await _speech.stop();
      if (mounted) {
        setState(() => _listening = false);
        _applyHeard(_heard);
      }
      return;
    }

    setState(() {
      _heard = '';
      _listening = true;
      _status = 'Listening…';
    });

    await _speech.listen(
      onResult: (res) {
        if (!mounted) return;
        setState(() {
          _heard = res.recognizedWords;
          if (res.finalResult) {
            _listening = false;
            _applyHeard(res.recognizedWords);
          }
        });
      },
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      partialResults: true,
      cancelOnError: true,
      listenMode: stt.ListenMode.dictation,
    );
  }

  void _applyHeard(String text) {
    final t = text.trim();
    if (t.isEmpty) {
      setState(() => _status = 'No speech heard. Tap the mic to try again.');
      return;
    }

    if (_isVoiceClearCommand(t)) {
      setState(() {
        _expression = '';
        _result = '';
        _heard = '';
        _status = 'Cleared';
      });
      return;
    }

    final expr = _spokenPhraseToMathExpr(t);
    if (expr == null || expr.isEmpty) {
      setState(() {
        _status = 'Could not understand a calculation. Try e.g. “seven plus 2”.';
      });
      return;
    }

    final evalStr = _evaluateMathExpr(expr);
    final displayExpr = expr.replaceAll('*', '×').replaceAll('/', '÷');

    setState(() {
      _expression = displayExpr;
      _result = evalStr;
      _status = evalStr == 'Error' ? 'Could not evaluate that expression.' : 'Done';
      _heard = '';
    });

    if (evalStr.isNotEmpty && evalStr != 'Error') {
      widget.onSave?.call(displayExpr, evalStr);
    }
  }

  Widget _voiceHint(String text) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF121A2A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(text),
          const Icon(Icons.volume_up, size: 18, color: Colors.purple),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 40),
          const Text(
            "Voice Calculator",
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(_status, style: const TextStyle(color: Colors.grey, fontSize: 14)),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF121A2A),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _expression.isEmpty ? '—' : _expression,
                  style: const TextStyle(color: Colors.grey, fontSize: 16),
                ),
                const SizedBox(height: 10),
                Text(
                  _result.isEmpty ? '0' : _result,
                  style: const TextStyle(fontSize: 36),
                ),
                if (_listening && _heard.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _heard,
                      style: TextStyle(color: Colors.purple.shade200, fontSize: 14),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 28),
          Material(
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _speechReady ? _toggleListen : _initSpeech,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 160,
                width: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: _listening
                        ? [Colors.purple.shade300, Colors.red.shade400]
                        : const [Colors.purple, Colors.blue],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (_listening ? Colors.red : Colors.purple).withOpacity(0.45),
                      blurRadius: _listening ? 28 : 20,
                    ),
                  ],
                ),
                child: Icon(
                  _listening ? Icons.mic : Icons.mic_none,
                  size: 70,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _listening ? 'Tap again to stop' : 'Tap to speak',
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView(
              children: [
                _voiceHint('"Seven plus 2"'),
                _voiceHint('"12 plus 7"'),
                _voiceHint('"Square root of 25"'),
                _voiceHint('"Multiply 6 by 8"'),
                _voiceHint('"Clear"'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* -------------------- KEYPAD SCREEN -------------------- */

class KeypadPage extends StatefulWidget {
  final void Function(String expr, String result)? onSave;
  const KeypadPage({super.key, this.onSave});

  @override
  State<KeypadPage> createState() => _KeypadPageState();
}

class _KeypadPageState extends State<KeypadPage> {
  String expression = "";
  String result = "";

  final List<String> buttons = const [
    "C",
    "⌫",
    "%",
    "÷",
    "7",
    "8",
    "9",
    "×",
    "4",
    "5",
    "6",
    "-",
    "1",
    "2",
    "3",
    "+",
    "+/-",
    "0",
    ".",
    "=",
  ];

  bool _isOperator(String s) => ['+', '-', '×', '÷', '%'].contains(s);

  void onButtonPressed(String btn) {
    setState(() {
      if (btn == 'C') {
        expression = '';
        result = '';
        return;
      }

      if (btn == '⌫') {
        if (expression.isNotEmpty)
          expression = expression.substring(0, expression.length - 1);
        return;
      }

      if (btn == '=') {
        _evaluate();
        return;
      }

      if (btn == '%') {
        _handlePercent();
        return;
      }

      if (btn == '+/-') {
        _toggleSign();
        return;
      }

      // advanced functions
      if (btn == 'sin' || btn == 'cos' || btn == 'tan') {
        expression += '$btn(';
        return;
      }
      if (btn == 'cot') {
        expression += '1/tan(';
        return;
      }
      if (btn == 'sec') {
        expression += '1/cos(';
        return;
      }
      if (btn == 'csc') {
        expression += '1/sin(';
        return;
      }
      if (btn == 'pow') {
        expression += '^';
        return;
      }
      if (btn == 'ln') {
        expression += 'ln(';
        return;
      }

      // if there's a current result and user types a number, start fresh
      if (result.isNotEmpty && (RegExp(r'[0-9.]').hasMatch(btn))) {
        expression = '';
        result = '';
      }

      // avoid consecutive operators
      if (_isOperator(btn)) {
        if (expression.isEmpty) {
          // if there's a displayed result, allow using it as the start
          if (result.isNotEmpty) {
            expression = result;
            result = '';
          } else {
            return;
          }
        }
        final last = expression[expression.length - 1];
        if (_isOperator(last)) {
          expression = expression.substring(0, expression.length - 1) + btn;
        } else {
          expression += btn;
        }
      } else {
        expression += btn;
      }
    });
  }

  bool showAdvanced = false;
  final List<String> advancedButtons = const [
    'sin',
    'cos',
    'tan',
    'cot',
    'sec',
    'csc',
    'pow',
    'ln',
  ];

  void _evaluate() {
    if (expression.isEmpty) return;
    final savedExpr = expression;
    final exp = expression.replaceAll('×', '*').replaceAll('÷', '/');
    try {
      Parser p = Parser();
      Expression ex = p.parse(exp);
      double eval = ex.evaluate(EvaluationType.REAL, ContextModel());
      result = eval.toString();
      expression = result;
      widget.onSave?.call(savedExpr, result);
    } catch (e) {
      result = 'Error';
    }
  }

  void _handlePercent() {
    if (expression.isEmpty) return;
    final exp = expression.replaceAll('×', '*').replaceAll('÷', '/');
    try {
      Parser p = Parser();
      Expression ex = p.parse(exp);
      double eval = ex.evaluate(EvaluationType.REAL, ContextModel());
      double perc = eval / 100.0;
      result = perc.toString();
      expression = result;
    } catch (e) {
      result = 'Error';
    }
  }

  void _toggleSign() {
    if (expression.isEmpty) return;
    final exp = expression.replaceAll('×', '*').replaceAll('÷', '/');
    try {
      Parser p = Parser();
      Expression ex = p.parse(exp);
      double eval = ex.evaluate(EvaluationType.REAL, ContextModel());
      double toggled = -eval;
      result = toggled.toString();
      expression = result;
    } catch (e) {
      result = 'Error';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 40),

          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              "Basic",
              style: TextStyle(fontSize: 18, color: Color.fromARGB(255, 249, 247, 249)),
            ),
          ),

          const SizedBox(height: 20),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF121A2A),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  expression.isEmpty ? '' : expression,
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 10),
                Text(
                  result.isEmpty ? '0' : result,
                  style: const TextStyle(fontSize: 40),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Advanced toggle
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => setState(() => showAdvanced = !showAdvanced),
                child: Text(showAdvanced ? 'Hide' : '...'),
              ),
            ],
          ),

          if (showAdvanced)
            Container(
              height: 120,
              margin: const EdgeInsets.only(top: 12, bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0F1A),
                borderRadius: BorderRadius.circular(12),
              ),
              child: GridView.count(
                padding: const EdgeInsets.all(8),
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                physics: const NeverScrollableScrollPhysics(),
                children: advancedButtons.map((btn) {
                  return InkWell(
                    onTap: () => onButtonPressed(btn),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF121A2A),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(btn, style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

          Expanded(
            child: GridView.builder(
              itemCount: buttons.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemBuilder: (context, i) {
                final btn = buttons[i];
                return InkWell(
                  onTap: () => onButtonPressed(btn),
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF121A2A),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Center(
                      child: Text(btn, style: const TextStyle(fontSize: 18)),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/* -------------------- HISTORY SCREEN -------------------- */

class HistoryPage extends StatelessWidget {
  final List<Map<String, String>> history;
  final VoidCallback? onClear;
  const HistoryPage({super.key, required this.history, this.onClear});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 40),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "History",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              OutlinedButton(
                onPressed: (history.isEmpty || onClear == null)
                    ? null
                    : onClear,
                child: const Text('Clear All'),
              ),
            ],
          ),
          const SizedBox(height: 20),

          Expanded(
            child: ListView(
              children: history.isEmpty
                  ? const [
                      // HistoryItem(expr: "12 + 7", result: "19"),
                      // HistoryItem(expr: "45 - 18", result: "27"),
                      // HistoryItem(expr: "6 × 8", result: "48"),
                      // HistoryItem(expr: "100 ÷ 4", result: "25"),
                      // HistoryItem(expr: "√25", result: "5"),
                    ]
                  : history
                        .map(
                          (h) => HistoryItem(
                            expr: h['expr'] ?? '',
                            result: h['result'] ?? '',
                          ),
                        )
                        .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class HistoryItem extends StatelessWidget {
  final String expr;
  final String result;

  const HistoryItem({super.key, required this.expr, required this.result});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121A2A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(expr),
          Row(
            children: [
              Text(result, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 10),
              const Icon(Icons.volume_up, color: Colors.purple, size: 18),
            ],
          ),
        ],
      ),
    );
  }
}
