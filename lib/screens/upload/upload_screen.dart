import 'dart:async';
import 'package:latlong2/latlong.dart';
import 'venue_picker.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/models/discovery_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/camera_capture_dialog.dart';
import '../../viewmodels/app_data.dart';
import '../../services/story_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

class UploadScreen extends StatefulWidget {
  final VoidCallback? onSubmissionSuccess;

  /// When set, the form edits this discovery instead of creating a new one,
  /// and pops with the updated discovery after saving.
  final Discovery? editing;

  const UploadScreen({super.key, this.onSubmissionSuccess, this.editing});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> with AppDataListener {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _significanceController = TextEditingController();

  CulturalCategory _selectedCategory = CulturalCategory.food;
  final ImagePicker _imagePicker = ImagePicker();

  String? _pickedImageName;
  Uint8List? _pickedImageBytes;
  String? _imageError;
  bool _isPickingImage = false;

  bool _isAiEnhancing = false;
  bool _aiEnhancedApplied = false;
  bool _isSubmitting = false;

  // Selected GPS coordinates
  double? _selectedLatitude;
  double? _selectedLongitude;
  bool _isLocating = false;

  // Edit mode: the post's current photo, and whether the user removed it.
  String? _existingImageUrl;
  bool _removeExistingPhoto = false;

  bool get _isEditing => widget.editing != null;
  bool get _hasPhoto => _pickedImageBytes != null || _existingImageUrl != null;

  @override
  void initState() {
    super.initState();
    final d = widget.editing;
    if (d != null) {
      _titleController.text = d.title;
      _locationController.text = d.location;
      _descriptionController.text = d.description;
      _significanceController.text = d.culturalSignificance ?? '';
      _selectedCategory = d.category;
      _selectedLatitude = d.latitude;
      _selectedLongitude = d.longitude;
      _existingImageUrl = d.hasCustomImage ? d.imageUrl : null;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    _significanceController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Photo Selection: Camera or Gallery via ImagePicker
  // ---------------------------------------------------------------------------
  Future<void> _pickPhoto(ImageSource source) async {
    setState(() {
      _isPickingImage = true;
      _imageError = null;
    });

    try {
      // In a browser, image_picker's "camera" source is only a file chooser,
      // so open a live camera view instead. Phones use their native camera.
      final XFile? file = source == ImageSource.camera && kIsWeb
          ? await CameraCaptureDialog.show(context)
          : await _imagePicker.pickImage(
              source: source,
              maxWidth: 1600,
              maxHeight: 1600,
              imageQuality: 85,
            );

      if (file == null) {
        setState(() => _isPickingImage = false);
        return;
      }

      // Read file bytes for validation and web/mobile preview support
      final bytes = await file.readAsBytes();

      // Validate reasonable file size (max 5 MB)
      const maxSizeBytes = 5 * 1024 * 1024;
      if (bytes.lengthInBytes > maxSizeBytes) {
        setState(() {
          _isPickingImage = false;
          _imageError =
              'Image is too large (${(bytes.lengthInBytes / (1024 * 1024)).toStringAsFixed(1)} MB). Please select a photo under 5 MB.';
        });
        return;
      }

      setState(() {
        _pickedImageName = file.name;
        _pickedImageBytes = bytes;
        _imageError = null;
        _isPickingImage = false;
      });
    } catch (e) {
      debugPrint('Photo picker error: $e');
      setState(() {
        _isPickingImage = false;
        _imageError = 'Unable to access camera or gallery. Please check device permissions.';
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Permission notice: $e', style: GoogleFonts.nunito()),
            backgroundColor: AppColors.coral,
          ),
        );
      }
    }
  }

  void _removePhoto() {
    setState(() {
      _pickedImageName = null;
      _pickedImageBytes = null;
      _imageError = null;
      if (_existingImageUrl != null) {
        _existingImageUrl = null;
        _removeExistingPhoto = true;
      }
    });
  }

  // ---------------------------------------------------------------------------
  // GPS Location Pinning
  // ---------------------------------------------------------------------------
  LatLng? get _venue => _selectedLatitude == null || _selectedLongitude == null
      ? null : LatLng(_selectedLatitude!, _selectedLongitude!);

  void _setVenue(LatLng point) {
    final previous = _venue;
    if (previous != null && _locationController.text ==
        'Near ${previous.latitude.toStringAsFixed(5)}, ${previous.longitude.toStringAsFixed(5)}') {
      _locationController.clear();
    }
    setState(() {
      _selectedLatitude = point.latitude;
      _selectedLongitude = point.longitude;
    });
  }

  Future<void> _pickVenue() async {
    final point = await Navigator.push<LatLng>(
      context, MaterialPageRoute(builder: (_) => VenuePicker(initial: _venue, address: _locationController.text)),
    );
    if (mounted && point != null) _setVenue(point);
  }

  Future<void> _useCurrentGpsLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);
    String? problem;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        problem = 'Location services are turned off.';
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          problem = 'Location permission was denied.';
        } else {
          final position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 15),
            ),
          );
          if (!mounted) return;
          _setVenue(LatLng(position.latitude, position.longitude));
        }
      }
    } catch (e) {
      debugPrint('Upload GPS error: $e');
      problem = 'Unable to get your location. Please try again.';
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          problem ??
              'Location pinned: ${_selectedLatitude!.toStringAsFixed(5)}, '
                  '${_selectedLongitude!.toStringAsFixed(5)}',
        ),
        backgroundColor: problem == null ? AppColors.primary : AppColors.coral,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  StoryDraft get _storyDraft => (
    title: _titleController.text.trim(),
    category: _selectedCategory.label,
    description: _descriptionController.text.trim(),
    significance: _significanceController.text.trim(),
  );

  Future<void> _triggerAiAssistant() async {
    if (_isAiEnhancing || _isSubmitting) return;
    if (!appData.discoveries.isSignedIn) {
      _showMessage('Sign in to use the AI Story Assistant.');
      return;
    }
    final draft = _storyDraft;
    if (draft.description.isEmpty) {
      _showMessage('Write a few words about the place first.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isAiEnhancing = true);
    try {
      final story = await enhanceStory(draft);
      if (!mounted || !appData.discoveries.isSignedIn) return;
      if (!TickerMode.valuesOf(context).enabled ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (_storyDraft != draft) {
        _showMessage('Your draft was kept. Tap the assistant again for a new suggestion.');
        return;
      }
      final apply = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Review AI suggestion'),
          scrollable: true,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(story.description),
              if (story.significance.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Cultural significance', style: TextStyle(fontWeight: FontWeight.bold)),
                Text(story.significance),
              ],
              const SizedBox(height: 16),
              const Text('Check names and facts before sharing. You can still edit the text.'),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Keep original')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Use suggestion')),
          ],
        ),
      );
      if (!mounted || apply != true || _storyDraft != draft) return;
      setState(() {
        _descriptionController.text = story.description;
        _significanceController.text = story.significance;
        _aiEnhancedApplied = true;
      });
    } on FunctionException catch (error) {
      if (!mounted) return;
      _showMessage(switch (error.status) {
        401 => 'Sign in again to use the assistant.',
        400 || 413 => 'Shorten your draft to 3,000 characters per field.',
        429 => 'The assistant is busy. Try again later.',
        502 => 'Gemini could not return a usable suggestion. Try again.',
        504 => 'The assistant timed out. Your draft is saved on this screen.',
        _ => 'The assistant is unavailable. Your draft is unchanged.',
      });
    } on TimeoutException {
      if (mounted) _showMessage('Request timed out. Your draft is unchanged.');
    } catch (_) {
      if (mounted) _showMessage('Could not get a suggestion. Your draft is unchanged.');
    } finally {
      if (mounted) setState(() => _isAiEnhancing = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Form Submission
  // ---------------------------------------------------------------------------
  void _showMessage(String message, {bool isError = true}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.coral : AppColors.primary,
        ),
      );
  }

  Future<void> _handleSubmit() async {
    FocusScope.of(context).unfocus();
    final discoveries = appData.discoveries;

    if (!discoveries.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please log in to share discoveries.'),
          backgroundColor: AppColors.coral,
          action: SnackBarAction(
            label: 'Log In',
            textColor: Colors.white,
            onPressed: () => Navigator.pushNamed(context, '/login'),
          ),
        ),
      );
      return;
    }

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      _showMessage('Please enter a title for this cultural discovery.');
      return;
    }
    if (_selectedLatitude == null || _selectedLongitude == null) {
      _showMessage(
        'Choose the place on the map, or use GPS if you are there now.',
      );
      return;
    }

    final profile = appData.profile.profile;
    final draft = Discovery(
      id: widget.editing?.id ?? '',
      title: title,
      category: _selectedCategory,
      location: _locationController.text.trim().isNotEmpty
          ? _locationController.text.trim()
          : 'Pinned location',
      description: _descriptionController.text.trim(),
      latitude: _selectedLatitude,
      longitude: _selectedLongitude,
      imageUrl: _existingImageUrl ?? '',
      contributor:
          profile?.username ?? widget.editing?.contributor ?? 'Explorer',
      culturalSignificance: _significanceController.text.trim(),
    );

    setState(() => _isSubmitting = true);
    final Discovery? saved = _isEditing
        ? await discoveries.update(
            widget.editing!,
            draft,
            newPhoto: _pickedImageBytes,
            removePhoto: _removeExistingPhoto && _pickedImageBytes == null,
          )
        : await discoveries.create(draft, photo: _pickedImageBytes);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (saved == null) {
      _showMessage(
        discoveries.lastError ?? 'Could not save. Please try again.',
      );
      return;
    }

    final reviewError = discoveries.reviewError;
    if (discoveries.photoRemoved) {
      await _showPhotoRemovedAlert(saved);
      if (!mounted) return;
    }
    if (_isEditing) {
      _showMessage(
        reviewError ??
            (saved.isApproved
                ? 'Changes saved and approved by AI review.'
                : saved.isRejected
                ? 'Changes saved, but the AI review rejected them: '
                      '${saved.reviewNote ?? ''}'
                : 'Changes saved. Your post is in review.'),
        isError: !saved.isApproved,
      );
      Navigator.pop(context, saved);
    } else {
      _showSuccessDialog(saved, reviewError);
    }
  }

  /// The AI accepted the place but its photo showed something else, so the
  /// photo was deleted. Tells the poster before the usual result.
  Future<void> _showPhotoRemovedAlert(Discovery saved) {
    // The form still shows the deleted photo; clear it to match the post.
    setState(() {
      _pickedImageBytes = null;
      _existingImageUrl = null;
    });
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF9F0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFFB4483A), width: 2),
        ),
        icon: const Icon(
          Icons.hide_image_rounded,
          size: 40,
          color: Color(0xFFB4483A),
        ),
        title: Text(
          'Photo removed',
          textAlign: TextAlign.center,
          style: GoogleFonts.fredoka(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: const Color(0xFFB4483A),
          ),
        ),
        content: Text(
          '${saved.reviewNote ?? 'Your photo does not show this place.'}\n\n'
          'The photo was wrong for "${saved.title}", so we removed it. Your '
          'post is still shared. Edit it from your profile to add a photo of '
          'the actual place.',
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(
            fontSize: 14,
            height: 1.4,
            fontWeight: FontWeight.w600,
            color: AppColors.darkBrown,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showSuccessDialog(Discovery saved, String? reviewError) {
    final String heading;
    final String status;
    final Color statusColor;
    final Color statusBackground;
    final String explanation;
    if (saved.isApproved) {
      heading = 'Discovery Published';
      status = 'Status: Approved ✓';
      statusColor = const Color(0xFF2E856E);
      statusBackground = const Color(0xFFD4F6E6);
      explanation =
          '${saved.reviewNote ?? 'The AI review approved your discovery.'} '
          'It now appears on the public map.';
    } else if (saved.isRejected) {
      heading = 'Discovery Not Accepted';
      status = 'Status: Rejected ✕';
      statusColor = const Color(0xFFB4483A);
      statusBackground = const Color(0xFFFBE3DF);
      explanation =
          '${saved.reviewNote ?? 'The AI review found this post is not a cultural place.'} '
          'You can edit it from your profile and it will be checked again.';
    } else {
      heading = 'Submission Received';
      status = 'Status: In Review ⏳';
      statusColor = const Color(0xFF7A6014);
      statusBackground = const Color(0xFFFFF0D1);
      explanation =
          reviewError ?? 'Your discovery is waiting for the AI review.';
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF9F0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF5A4D47), width: 2),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Text(
              heading,
              textAlign: TextAlign.center,
              style: GoogleFonts.fredoka(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: saved.isRejected ? statusColor : AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFDFF7F2),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary, width: 2),
              ),
              child: Center(
                child: Icon(
                  _selectedCategory.icon,
                  size: 36,
                  color: _selectedCategory.textColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _titleController.text.trim().isNotEmpty
                  ? _titleController.text.trim()
                  : 'Cultural Discovery',
              textAlign: TextAlign.center,
              style: GoogleFonts.fredoka(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.darkBrown,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: statusBackground,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: statusColor),
              ),
              child: Text(
                status,
                style: GoogleFonts.fredoka(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              explanation,
              textAlign: TextAlign.center,
              style: GoogleFonts.nunito(
                fontSize: 12,
                color: AppColors.secondaryText,
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _resetForm();
                if (widget.onSubmissionSuccess != null) {
                  widget.onSubmissionSuccess!();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFF336E67), width: 1.8),
                ),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 10,
                ),
              ),
              child: Text(
                'Done & View Profile',
                style: GoogleFonts.fredoka(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _resetForm() {
    _titleController.clear();
    _locationController.clear();
    _descriptionController.clear();
    _significanceController.clear();
    setState(() {
      _selectedCategory = CulturalCategory.food;
      _pickedImageName = null;
      _pickedImageBytes = null;
      _imageError = null;
      _aiEnhancedApplied = false;
      _selectedLatitude = null;
      _selectedLongitude = null;
      _existingImageUrl = null;
      _removeExistingPhoto = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 110),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),

                  // 1. Header Section (Responsive with Expanded to prevent overflow)
                  _buildHeader(),

                  const SizedBox(height: 18),

                  // 2. Photo & Visuals Section (Camera & Gallery picker with preview)
                  _buildPhotoSection(),

                  const SizedBox(height: 20),

                  // 3. Category Selector
                  _buildCategorySelector(),

                  const SizedBox(height: 20),

                  // 4. Gem Title Field
                  _buildTextField(
                    label: 'Cultural Gem Title',
                    hintText: 'e.g. Rome Colosseum, Tsukiji Market, Sibu Heritage Lane',
                    controller: _titleController,
                    icon: Icons.edit_location_alt_rounded,
                  ),

                  const SizedBox(height: 16),

                  // 5. Location & Address with GPS button
                  _buildLocationField(),

                  const SizedBox(height: 16),

                  // 6. Cultural Description & AI Assistant
                  _buildDescriptionSection(),

                  const SizedBox(height: 16),

                  // 7. Cultural Significance
                  _buildTextField(
                    label: 'Cultural Significance & Heritage Note (Optional)',
                    hintText: 'Why is this place culturally significant to the community or regional heritage?',
                    controller: _significanceController,
                    maxLines: 2,
                    icon: Icons.history_edu_rounded,
                  ),

                  const SizedBox(height: 20),

                  // 8. Community Guidelines Card
                  _buildCommunityGuidelinesCard(),

                  const SizedBox(height: 24),

                  // 9. Submit Button
                  _buildSubmitButton(),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Header Section (Fully Responsive - No Overflow)
  // ---------------------------------------------------------------------------
  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isEditing) ...[
                    GestureDetector(
                      onTap: () => Navigator.maybePop(context),
                      child: const Icon(Icons.arrow_back_rounded, size: 24),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    _isEditing ? 'Edit Discovery' : 'Add Discovery',
                    style: GoogleFonts.fredoka(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkBrown,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.location_on_rounded, size: 18),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                _isEditing ? 'Saving changes runs the AI review again.' : 'Submit authentic local food, heritage, murals or crafts.',
                style: GoogleFonts.nunito(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF0D1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2C46E), width: 1.4),
          ),
          child: Text(
            'Community',
            style: GoogleFonts.fredoka(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF2E2420),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Photo & Visuals Section (Take Photo & Upload Photo with Preview)
  // ---------------------------------------------------------------------------
  Widget _buildPhotoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Photo & Visuals',
          style: GoogleFonts.fredoka(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.darkBrown,
          ),
        ),
        const SizedBox(height: 8),

        // Photo Preview or Empty Box
        Container(
          width: double.infinity,
          height: 190,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _imageError != null
                  ? AppColors.coral
                  : const Color(0xFF5A4D47),
              width: 1.8,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0xFFD6CBC3),
                offset: Offset(0, 4),
                blurRadius: 0,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: _hasPhoto
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      // Display image from bytes (cross-platform Android + Web compatible)
                      _pickedImageBytes != null
                          ? Image.memory(_pickedImageBytes!, fit: BoxFit.cover)
                          : Image.network(
                              _existingImageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(Icons.broken_image_outlined),
                              ),
                            ),
                      // Top Action Overlay: Remove / Replace buttons
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: _removePhoto,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.close_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Remove',
                                      style: GoogleFonts.nunito(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Bottom Tag showing photo attached
                      Positioned(
                        bottom: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _pickedImageName != null &&
                                        _pickedImageName!.length > 18
                                    ? '${_pickedImageName!.substring(0, 16)}...'
                                    : (_pickedImageName ?? 'Photo attached'),
                                style: GoogleFonts.nunito(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: const Color(0xFFDFF7F2),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.add_a_photo_outlined,
                              size: 26,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Attach Location Photo',
                            style: GoogleFonts.fredoka(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkBrown,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Take a clear picture or upload from device gallery (Max 5 MB)',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.nunito(
                              fontSize: 11,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),

        // Error message if file is oversized or unreadable
        if (_imageError != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              _imageError!,
              style: GoogleFonts.nunito(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Colors.red[700],
              ),
            ),
          ),
        ],

        const SizedBox(height: 10),

        // 2 Action Buttons: "Take Photo" & "Upload Photo"
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isPickingImage
                    ? null
                    : () => _pickPhoto(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_rounded, size: 18),
                label: Text(
                  'Take Photo',
                  style: GoogleFonts.fredoka(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.darkBrown,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF5A4D47), width: 1.6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isPickingImage
                    ? null
                    : () => _pickPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: Text(
                  'Upload Photo',
                  style: GoogleFonts.fredoka(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.darkBrown,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF5A4D47), width: 1.6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Category Selector
  // ---------------------------------------------------------------------------
  String? _categoryImagePath(CulturalCategory category) {
  switch (category) {
    case CulturalCategory.food:
      return 'assets/images/food_icon.png';

    case CulturalCategory.heritage:
      return 'assets/images/heritage_icon.png';

    case CulturalCategory.murals:
      return 'assets/images/artwork_icon.png';

    case CulturalCategory.crafts:
      return 'assets/images/craft_icon.png';

    case CulturalCategory.other:
      return 'assets/images/other_icon.png';
  }
}
Widget _buildCategorySelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cultural Category',
          style: GoogleFonts.fredoka(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.darkBrown,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: CulturalCategory.values.map((cat) {
            final isSelected = _selectedCategory == cat;

            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedCategory = cat),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? cat.color : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.darkBrown
                          : const Color(0xFFD6CBC3),
                      width: isSelected ? 1.8 : 1.2,
                    ),
                    boxShadow: isSelected
                        ? const [
                            BoxShadow(
                              color: Color(0xFFD6CBC3),
                              offset: Offset(0, 3),
                              blurRadius: 0,
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    children: [
                      Builder(
                        builder: (context) {
                          final imagePath = _categoryImagePath(cat);

                          return SizedBox(
                            width: 38,
                            height: 38,
                            child: imagePath != null
                                ? Image.asset(
                                    imagePath,
                                    fit: BoxFit.contain,
                                  )
                                : Icon(
                                    cat.icon,
                                    size: 30,
                                    color: cat.textColor,
                                  ),
                          );
                        },
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          cat.label,
                          style: GoogleFonts.fredoka(
                            fontSize: 11.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: AppColors.darkBrown,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Custom Text Field Helper
  // ---------------------------------------------------------------------------
  Widget _buildTextField({
    required String label,
    required String hintText,
    required TextEditingController controller,
    int maxLines = 1,
    IconData? icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.fredoka(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: AppColors.darkBrown,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.darkBrown, width: 1.8),
            boxShadow: const [
              BoxShadow(
                color: Color(0xFFD6CBC3),
                offset: Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            maxLines: maxLines,
            style: GoogleFonts.nunito(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.darkBrown,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: GoogleFonts.nunito(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF9E9590),
              ),
              prefixIcon: icon != null
                  ? Icon(icon, color: AppColors.primary, size: 20)
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. Location Field (Responsive - No Overflow)
  // ---------------------------------------------------------------------------
  Widget _buildLocationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'Location & Address',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.fredoka(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkBrown,
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _isLocating || _isSubmitting ? null : _useCurrentGpsLocation,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.lightMint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary, width: 1.2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.my_location_rounded,
                      size: 12,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _isLocating
                          ? 'Locating...'
                          : 'Use GPS here',
                      style: GoogleFonts.fredoka(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.darkBrown, width: 1.8),
            boxShadow: const [
              BoxShadow(
                color: Color(0xFFD6CBC3),
                offset: Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: TextField(
            controller: _locationController,
            style: GoogleFonts.nunito(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.darkBrown,
            ),
            decoration: InputDecoration(
              hintText: 'Place name, street, city and country',
              hintStyle: GoogleFonts.nunito(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF9E9590),
              ),
              prefixIcon: const Icon(
                Icons.pin_drop_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Already left? Pin the place you visited. Typing an address does not move the pin.',
          style: TextStyle(fontSize: 12, color: AppColors.darkBrown),
        ),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _isLocating || _isSubmitting ? null : _pickVenue,
            icon: const Icon(Icons.map_outlined),
            label: Text(_venue == null ? 'Choose on map' : 'View or change pin'),
          ),
        ),
        if (_venue != null)
          Text('Venue pin: ${_selectedLatitude!.toStringAsFixed(5)}, ${_selectedLongitude!.toStringAsFixed(5)}'),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Description Field & AI Assistant (Responsive - No Overflow)
  // ---------------------------------------------------------------------------
  Widget _buildDescriptionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Cultural Description',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.fredoka(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkBrown,
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _isAiEnhancing ? null : _triggerAiAssistant,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE8E0F8), Color(0xFFFFE0ED)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF9D83B8),
                    width: 1.4,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xFFD6CBC3),
                      offset: Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isAiEnhancing)
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF6B4B8A),
                          ),
                        ),
                      )
                    else
                      const Text('✨', style: TextStyle(fontSize: 12)),
                    const SizedBox(width: 4),
                    Text(
                      _isAiEnhancing ? 'Enhancing...' : 'AI Story Assistant',
                      style: GoogleFonts.fredoka(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF5A3E77),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.darkBrown, width: 1.8),
            boxShadow: const [
              BoxShadow(
                color: Color(0xFFD6CBC3),
                offset: Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Text(
                  'The assistant sends your title, category, description and cultural notes to Gemini for editing.',
                  style: TextStyle(fontSize: 12, color: AppColors.darkBrown),
                ),
              ),
              TextField(
                controller: _descriptionController,
                maxLines: 4,
                style: GoogleFonts.nunito(
                  fontSize: 13.5,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkBrown,
                ),
                decoration: InputDecoration(
                  hintText: 'Describe what makes this place special, how traditional items are made, or local tips...',
                  hintStyle: GoogleFonts.nunito(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF9E9590),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(14),
                ),
              ),
              if (_aiEnhancedApplied)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3EDFB),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFFBCA7D4),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('✨', style: TextStyle(fontSize: 11)),
                      const SizedBox(width: 4),
                      Text(
                        'AI suggestion applied',
                        style: GoogleFonts.nunito(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF5A3E77),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 7. Community Guidelines Card
  // ---------------------------------------------------------------------------
  Widget _buildCommunityGuidelinesCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FAF9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF95D1C8), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: Color(0xFFD4F6E6),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              size: 18,
              color: Color(0xFF2E856E),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Automatic AI Review',
                  style: GoogleFonts.fredoka(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2E856E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'When you submit, AI checks your photo and description. Food spots, heritage sites, murals, crafts and other cultural attractions appear on the Cultural Map right away; unrelated posts are rejected with a reason. Curated Hunt collectibles are curated separately by the LoraGuide team.',
                  style: GoogleFonts.nunito(
                    fontSize: 11.5,
                    color: const Color(0xFF4A6B65),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 8. Submit Button
  // ---------------------------------------------------------------------------
  Widget _buildSubmitButton() {
    return GestureDetector(
      onTap: _isSubmitting || _isAiEnhancing || _isLocating ? null : _handleSubmit,
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF336E67), width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFF336E67),
              offset: Offset(0, 4),
              blurRadius: 0,
            ),
          ],
        ),
        child: Center(
          child: _isSubmitting
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Saving & AI checking...',
                      style: GoogleFonts.fredoka(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.cloud_upload_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isEditing
                          ? 'Save Changes'
                          : 'Submit Discovery',
                      style: GoogleFonts.fredoka(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
