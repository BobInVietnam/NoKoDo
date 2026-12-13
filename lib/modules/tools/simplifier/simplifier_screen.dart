import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nodyslexia/customwigdets/custom_app_bar.dart';
import 'package:provider/provider.dart';
import 'package:nodyslexia/modules/tools/simplifier/simplifier_viewmodel.dart';

class SimplifierScreen extends StatefulWidget {
  const SimplifierScreen({super.key});

  @override
  State<SimplifierScreen> createState() => _SimplifierScreenState();
}

class _SimplifierScreenState extends State<SimplifierScreen> {
  late final TextEditingController _inputController;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController();
    // Keep text field in sync with viewmodel if changed
    _inputController.addListener(() {
      context.read<SimplifierViewModel>().setInputText(_inputController.text);
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _copyToClipboard(String text) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã sao chép kết quả vào bộ nhớ tạm!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Size screenSize = MediaQuery.sizeOf(context);

    final useVerticalLayout = screenSize.width < screenSize.height;
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final viewModel = context.watch<SimplifierViewModel>();
    final textTheme = Theme.of(context).textTheme;

    // Sync from viewmodel text if needed (e.g. if cleared)
    if (viewModel.inputText != _inputController.text) {
      _inputController.text = viewModel.inputText;
    }

    return Scaffold(
      backgroundColor: Colors.grey[200],
      appBar: isKeyboardOpen ? null : CustomAppBar(title: "Đơn giản hóa câu từ"),
      body: SafeArea(
        child: Padding(
          padding: isKeyboardOpen ? EdgeInsets.zero : const EdgeInsets.all(20),
          child: Column(
            children: [
              if (!isKeyboardOpen) const SizedBox(height: 16),
              // Side-by-side Input and Output Panel
              Expanded(
                key: const ValueKey('simplifierEditor'),
                child:
                    useVerticalLayout
                        ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Left Box (Input Panel)
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.blueAccent.withValues(alpha: 0.5),
                                    width: 2,
                                  ),
                                ),
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _inputController,
                                        maxLines: null,
                                        expands: true,
                                        textAlignVertical: TextAlignVertical.top,
                                        decoration: const InputDecoration(
                                          hintText:
                                              'Câu chưa được đơn giản hóa được viết ở đây',
                                          border: InputBorder.none,
                                        ),
                                        style: textTheme.bodyMedium,
                                      ),
                                    ),
                                    if (!isKeyboardOpen && viewModel.inputText.isNotEmpty)
                                      Align(
                                        alignment: Alignment.bottomRight,
                                        child: TextButton.icon(
                                          icon: const Icon(
                                            Icons.clear,
                                            size: 18,
                                          ),
                                          label: const Text('Xóa'),
                                          onPressed: () {
                                            viewModel.clearInput();
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),

                            if (!isKeyboardOpen) const Divider(),
                            // Right Box (Output Panel)
                            if (!isKeyboardOpen) Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.blueAccent.withValues(alpha: 0.5),
                                    width: 2,
                                  ),
                                ),
                                padding: const EdgeInsets.all(16),
                                child:
                                    viewModel.isLoading
                                        ? const Center(
                                          child: CircularProgressIndicator(),
                                        )
                                        : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Expanded(
                                              child: SingleChildScrollView(
                                                child: SelectionArea(
                                                  child: Text(
                                                    viewModel
                                                            .simplifiedText
                                                            .isNotEmpty
                                                        ? viewModel
                                                            .simplifiedText
                                                        : 'Câu đã được đơn giản hóa',
                                                    style: textTheme.bodyMedium!
                                                        .copyWith(
                                                          color:
                                                              viewModel
                                                                      .simplifiedText
                                                                      .isNotEmpty
                                                                  ? Colors
                                                                      .grey[700]
                                                                  : Colors
                                                                      .grey[400],
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            if (viewModel
                                                .simplifiedText
                                                .isNotEmpty)
                                              Align(
                                                alignment:
                                                    Alignment.bottomRight,
                                                child: ElevatedButton.icon(
                                                  onPressed:
                                                      () => _copyToClipboard(
                                                        viewModel
                                                            .simplifiedText,
                                                      ),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        Colors.teal[50],
                                                    foregroundColor:
                                                        Colors.teal[800],
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.copy,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Sao chép kết quả',
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                              ),
                            ),
                          ],
                        )
                        : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Left Box (Input Panel)
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.blueAccent.withValues(alpha: 0.5),
                                    width: 2,
                                  ),
                                ),
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _inputController,
                                        maxLines: null,
                                        expands: true,
                                        textAlignVertical: TextAlignVertical.top,
                                        decoration: const InputDecoration(
                                          hintText:
                                              'Câu chưa được đơn giản hóa được viết ở đây',
                                          border: InputBorder.none,
                                        ),
                                        style: textTheme.bodyMedium,
                                      ),
                                    ),
                                    if (!isKeyboardOpen && viewModel.inputText.isNotEmpty)
                                      Align(
                                        alignment: Alignment.bottomRight,
                                        child: TextButton.icon(
                                          icon: const Icon(
                                            Icons.clear,
                                            size: 18,
                                          ),
                                          label: const Text('Xóa'),
                                          onPressed: () {
                                            viewModel.clearInput();
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),

                            // Central Arrow Icon/Button
                            if (!isKeyboardOpen) Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                              ),
                              child: Center(
                                child: Container(
                                  width: 60,
                                  height: 100,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.blueAccent.withValues(alpha: 0.5),
                                      width: 2,
                                    ),
                                  ),
                                  child: Center(
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.arrow_forward,
                                        size: 32,
                                        color: Colors.black87,
                                      ),
                                      onPressed: () => viewModel.simplify(),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Right Box (Output Panel)
                            if (!isKeyboardOpen) Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.blueAccent.withValues(alpha: 0.5),
                                    width: 2,
                                  ),
                                ),
                                padding: const EdgeInsets.all(16),
                                child:
                                    viewModel.isLoading
                                        ? const Center(
                                          child: CircularProgressIndicator(),
                                        )
                                        : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Expanded(
                                              child: SingleChildScrollView(
                                                child: SelectionArea(
                                                  child: Text(
                                                    viewModel
                                                            .simplifiedText
                                                            .isNotEmpty
                                                        ? viewModel
                                                            .simplifiedText
                                                        : 'Câu đã được đơn giản hóa',
                                                    style: textTheme.bodyMedium!
                                                        .copyWith(
                                                          color:
                                                              viewModel
                                                                      .simplifiedText
                                                                      .isNotEmpty
                                                                  ? Colors
                                                                      .grey[700]
                                                                  : Colors
                                                                      .grey[400],
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            if (viewModel
                                                .simplifiedText
                                                .isNotEmpty)
                                              Align(
                                                alignment:
                                                    Alignment.bottomRight,
                                                child: ElevatedButton.icon(
                                                  onPressed:
                                                      () => _copyToClipboard(
                                                        viewModel
                                                            .simplifiedText,
                                                      ),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        Colors.teal[50],
                                                    foregroundColor:
                                                        Colors.teal[800],
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.copy,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Sao chép kết quả',
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                              ),
                            ),
                          ],
                        ),
              ),

              if (!isKeyboardOpen) const SizedBox(height: 24),

              // Bottom Navigation & Actions Row
              if (!isKeyboardOpen) Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed:
                        viewModel.isLoading ? null : () => viewModel.simplify(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 48,
                        vertical: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: Colors.green, width: 2),
                      ),
                    ),
                    child: Text(
                      'Đơn giản hóa câu',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
