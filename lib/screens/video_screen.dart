import 'package:flutter/material.dart';
import 'package:tpstreams_player_sdk/tpstreams_player_sdk.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class VideoScreen extends StatefulWidget {
  final String assetId;
  final String accessToken;
  final bool showDownloadOption;
  final Map<String, String>? metadata;

  const VideoScreen({
    super.key,
    required this.assetId,
    required this.accessToken,
    this.showDownloadOption = false,
    this.metadata,
  });

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> with WidgetsBindingObserver {
  late TPStreamsPlayerController _controller;
  bool _isPlaying = false;
  final _downloadManager = TPStreamsDownloadManager();
  
  // PDF viewer state (similar to TPStreamsVideoPlayerPage)
  bool _showPdf = false;
  bool _isInitializing = true;
  String? _pdfError;
  final PdfViewerController _pdfViewerController = PdfViewerController();
  
  // Cached TPStreams player widget to prevent rebuilding
  // CRITICAL: This widget is created once and reused
  Widget? _cachedTPStreamsPlayerWidget;
  
  // Free public PDF for testing
  final String _pdfUrl = 'https://icseindia.org/document/sample.pdf';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // CRITICAL: Initialize player in post-frame callback (matches client code)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onPlayerValueChanged);
    _pdfViewerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // CRITICAL: Cache the video player widget to avoid rebuilding (like in client code)
    // This is created once and never recreated
    _cachedTPStreamsPlayerWidget ??= TPStreamPlayer(
      assetId: widget.assetId,
      accessToken: widget.accessToken,
      showDownloadOption: widget.showDownloadOption,
      metadata: widget.metadata,
      onPlayerCreated: (controller) {
        _controller = controller;
        _controller.addListener(_onPlayerValueChanged);
      },
    );

    if (_isInitializing) {
      return Scaffold(
        appBar: AppBar(title: const Text('Loading...')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_showPdf ? 'PDF Viewer' : 'Video Player'),
      ),
      body: Column(
        children: [
          // CRITICAL: Both PlatformViews are ALWAYS in the widget tree
          // We use Offstage to hide/show them without unmounting
          Expanded(
            child: Stack(
              children: [
                // Video Player - ALWAYS MOUNTED, visibility controlled by Offstage
                Offstage(
                  offstage: _showPdf,
                  child: Column(
                    children: [
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: _cachedTPStreamsPlayerWidget!,
                      ),
                      // Player controls (only visible when video is shown)
                      if (!_showPdf) ...[
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                              iconSize: 32,
                              onPressed: () {
                                if (_isPlaying) {
                                  _controller.pause();
                                } else {
                                  _controller.play();
                                }
                              },
                            ),
                            if (widget.showDownloadOption) ...[
                              const SizedBox(width: 16),
                              ElevatedButton.icon(
                                onPressed: () {
                                  _downloadManager.startDownload(
                                    widget.assetId,
                                    widget.accessToken,
                                    widget.metadata,
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Download started'),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.download),
                                label: const Text('Download'),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                
                // PDF Viewer - ALWAYS MOUNTED, visibility controlled by Offstage
                Offstage(
                  offstage: !_showPdf,
                  child: _buildPdfViewer(),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Toggle button to switch between Video and PDF
          ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _showPdf = !_showPdf;
              });
            },
            icon: Icon(_showPdf ? Icons.video_library : Icons.picture_as_pdf),
            label: Text(_showPdf ? 'Show Video' : 'Show PDF'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              backgroundColor: _showPdf ? Colors.blue : Colors.orange,
            ),
          ),
          
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildPdfViewer() {
    if (_pdfError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text('Error loading PDF: $_pdfError'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _pdfError = null;
                });
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    // Syncfusion PDF Viewer (same as in client code)
    // This is a PlatformView on Android
    return SfPdfViewer.network(
      _pdfUrl,
      controller: _pdfViewerController,
      onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
        setState(() {
          _pdfError = details.error;
        });
      },
    );
  }

  void _onPlayerValueChanged() {
    final newIsPlaying = _controller.value.isPlaying;
    if (newIsPlaying != _isPlaying) {
      setState(() {
        _isPlaying = newIsPlaying;
      });
    }
  }
}