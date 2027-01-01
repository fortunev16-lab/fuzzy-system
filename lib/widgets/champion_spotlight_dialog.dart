import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../services/pulse_analytics_service.dart';
import '../theme/app_theme.dart';
import '../utils/url_utils.dart';
import 'pressable_scale.dart';
import 'premium_gradient_card.dart';
import 'squad_button.dart';
import 'squad_sheet.dart';

class ChampionSpotlightDialog extends StatefulWidget {
  final int initialRank;

  const ChampionSpotlightDialog({super.key, this.initialRank = 1});

  @override
  State<ChampionSpotlightDialog> createState() =>
      _ChampionSpotlightDialogState();
}

class _ChampionSpotlightDialogState extends State<ChampionSpotlightDialog> {
  late int _selectedRank;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _shoutoutController = TextEditingController();
  final TextEditingController _linkController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();

  String _selectedCategory = 'Music';
  final String _selectedLinkType = 'web';
  final ImagePicker _picker = ImagePicker();
  XFile? _selectedImage;
  bool _isUploading = false;
  String? _errorMessage;
  Set<int> _occupiedRanks = {};
  StreamSubscription<DatabaseEvent>? _spotlightSub;

  final List<String> _categories = [
    'Music',
    'Game',
    'App',
    'Project',
    'Shop',
    'Social',
  ];

  @override
  void initState() {
    super.initState();
    _selectedRank = widget.initialRank;
    _spotlightSub = PulseAnalyticsService().getTop3SpotlightsStream().listen((
      event,
    ) {
      final Set<int> occupied = {};
      final raw = event.snapshot.value;
      if (raw is Map) {
        final rootMap = Map<String, dynamic>.from(raw);
        for (int r = 1; r <= 3; r++) {
          final key = 'rank_$r';
          if (rootMap[key] is Map) {
            final item = Map<String, dynamic>.from(rootMap[key] as Map);
            if (PulseAnalyticsService.isSpotlightActive(item)) {
              occupied.add(r);
            }
          }
        }
      }
      if (mounted) {
        setState(() {
          _occupiedRanks = occupied;
          if (_occupiedRanks.contains(_selectedRank)) {
            final open = [1, 2, 3].where((r) => !_occupiedRanks.contains(r));
            if (open.isNotEmpty) {
              _selectedRank = open.first;
            }
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _spotlightSub?.cancel();
    _titleController.dispose();
    _shoutoutController.dispose();
    _linkController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  String get _currentPrice => _selectedRank == 1 ? '100 KES' : '50 KES';

  Color get _rankAccent {
    if (_selectedRank == 1) return const Color(0xFFF0B454);
    if (_selectedRank == 2) return AppColors.skyAccent;
    return AppColors.tealSoft;
  }

  Future<void> _pickImage() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (photo != null) {
        setState(() {
          _selectedImage = photo;
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() => _errorMessage = "Could not open photo picker: $e");
    }
  }

  /// Uploads the picked image to Cloudinary and returns its https URL.
  /// Returns null if the upload fails or times out. Raw image bytes are
  /// never written to Firebase.
  Future<String?> _uploadToCloudinary(XFile file) async {
    try {
      final Uri uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/dmqceqtbw/image/upload',
      );
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = 'squad_wallpapers'
        ..files.add(await http.MultipartFile.fromPath('file', file.path));

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 15),
      );
      if (streamedResponse.statusCode != 200) return null;

      final respStr = await streamedResponse.stream.bytesToString().timeout(
        const Duration(seconds: 10),
      );
      final Map<String, dynamic> data = json.decode(respStr);
      final String? url = data['secure_url'] as String?;
      if (url != null && url.startsWith('https://') && url.length < 500) {
        return url;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  void _submitPaidSpotlightByEmail() async {
    if (_titleController.text.trim().isEmpty) {
      setState(() => _errorMessage = "Please enter your project name!");
      return;
    }
    if (_occupiedRanks.contains(_selectedRank)) {
      setState(
        () => _errorMessage = _occupiedRanks.length >= 3
            ? "All 3 spotlight spots are booked today. Try again tomorrow!"
            : "Spot #$_selectedRank is currently occupied. Please choose an open spot!",
      );
      return;
    }
    final String contact = _contactController.text.trim();
    if (contact.isEmpty) {
      setState(
        () => _errorMessage =
            "Please add an email or phone so we can reach you about payment!",
      );
      return;
    }
    if (contact.length > 120) {
      setState(
        () => _errorMessage =
            "Contact is too long. Keep it under 120 characters.",
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    // 1. Show Payment Confirmation Dialog FIRST so user knows what's happening
    final bool? confirmed = await showSquadDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (confirmCtx) => AlertDialog(
        backgroundColor: AppColors.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(
            color: AppColors.goldAccent.withValues(alpha: 0.40),
            width: 1,
          ),
        ),
        title: const Row(
          children: [
            Icon(
              Icons.hourglass_top_rounded,
              color: AppColors.goldAccent,
              size: 22,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                "1-Hour PayPal Payment",
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Once you send your booking email for Spotlight #$_selectedRank ($_currentPrice), please pay within 1 hour via M-Pesa / payment details sent in our email reply.",
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.42,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.goldAccent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadii.chip),
                border: Border.all(
                  color: AppColors.goldAccent.withValues(alpha: 0.26),
                ),
              ),
              child: const Text(
                "Your spot goes live only after we confirm payment. If payment is not sent within 1 hour, your request will be removed and the spot will stay open.",
                style: TextStyle(
                  color: AppColors.amberSoft,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.38,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              "Don't have the money ready to send within the hour? You can stop posting here.",
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                height: 1.38,
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(confirmCtx).pop(false),
            child: const Text(
              "Stop Posting",
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(confirmCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.goldAccent,
              foregroundColor: AppColors.onAccent,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              "Post & Pay in 1 Hr",
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    if (!mounted) return;
    setState(() {
      _isUploading = true;
      _errorMessage = null;
    });

    try {
      String uploadedUrl =
          'https://res.cloudinary.com/dmqceqtbw/image/upload/v1783013476/back_t3tv9n.png';
      if (_selectedImage != null) {
        final String? cloudUrl = await _uploadToCloudinary(_selectedImage!);
        if (!mounted) return;
        if (cloudUrl == null) {
          // Never fall back to Base64 in Firebase. Ask the user to retry.
          setState(() {
            _isUploading = false;
            _errorMessage =
                "Image upload failed. Check your connection and try again. Your spotlight was not posted.";
          });
          return;
        }
        uploadedUrl = cloudUrl;
      }

      // Final guard: only save a short https URL to Firebase.
      if (!uploadedUrl.startsWith('https://') || uploadedUrl.length >= 500) {
        if (mounted) {
          setState(() {
            _isUploading = false;
            _errorMessage =
                "Image upload failed. Please try again. Your spotlight was not posted.";
          });
        }
        return;
      }

      final String title = _titleController.text.trim();
      final String shoutout = _shoutoutController.text.trim();
      final String link = formatWebsiteUrl(_linkController.text);

      // Strict safeguard: NEVER put base64 or long data strings into the email body
      final bool isCleanWebUrl =
          (uploadedUrl.startsWith('http://') ||
              uploadedUrl.startsWith('https://')) &&
          uploadedUrl.length < 300;
      final String emailImageLine = isCleanWebUrl
          ? "Image URL: $uploadedUrl"
          : "Artwork: Image selected in app (please attach your image file to this email if needed)";

      final Uri mailtoUri = createMailtoUri(
        recipient: 'my.squad.global@gmail.com',
        subject:
            "Spotlight Booking Spot #$_selectedRank ($_currentPrice) - $title",
        body:
            "Hey My Squad Team!\n\n"
            "I want to book Spotlight Spot #$_selectedRank ($_currentPrice) for my project.\n\n"
            "Project Title: $title\n"
            "Category: $_selectedCategory\n"
            "Pitch: ${shoutout.isNotEmpty ? shoutout : 'Featured on My Squad Spotlight'}\n"
            "Link: ${link.isNotEmpty ? link : 'N/A'}\n"
            "Contact: $contact\n"
            "$emailImageLine\n\n"
            "Please reply with your payment details so I can complete payment within 1 hour. Thanks!",
      );

      bool launched = false;
      try {
        if (await canLaunchUrl(mailtoUri)) {
          launched = await launchUrl(mailtoUri);
        } else {
          launched = await launchUrl(mailtoUri);
        }
      } catch (_) {
        launched = false;
      }

      if (!launched) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              "Email app did not open automatically. Please email my.squad.global@gmail.com directly.",
            ),
          ),
        );
      }

      // Send the booking to the admin moderation queue. It goes live only
      // after payment is confirmed on the admin website.
      await PulseAnalyticsService().requestSpotlightBooking(
        rank: _selectedRank,
        projectTitle: title,
        projectCategory: _selectedCategory,
        imageUrl: uploadedUrl,
        linkUrl: link,
        shoutout: shoutout.isNotEmpty
            ? shoutout
            : "Featured on My Squad Spotlight",
        linkType: _selectedLinkType,
        contact: contact,
      );

      if (mounted) setState(() => _isUploading = false);

      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            "Spotlight #$_selectedRank request sent! Pay $_currentPrice within 1 hr (check our email reply). Your spot goes live after we confirm payment.",
          ),
        ),
      );

      if (mounted) navigator.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _errorMessage = "Submission error: $e";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color rankThemeColor = _rankAccent;
    final PremiumCardCategory category = _selectedRank == 1
        ? PremiumCardCategory.shop
        : (_selectedRank == 2
              ? PremiumCardCategory.gaming
              : PremiumCardCategory.spotlightTeal);
    final bool allTaken = _occupiedRanks.length >= 3;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.sheet),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: PremiumGradientCard(
              category: category,
              waveVariant: _selectedRank,
              borderRadius: AppRadii.sheet,
              padding: const EdgeInsets.all(22),
              enablePressScale: false,
              shadowOpacity: 0.24,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: rankThemeColor.withValues(alpha: 0.13),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: rankThemeColor.withValues(alpha: 0.24),
                              ),
                            ),
                            child: Icon(
                              Icons.rocket_launch_rounded,
                              color: rankThemeColor,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            "Feature in spotlight",
                            style: Theme.of(
                              context,
                            ).textTheme.headlineSmall?.copyWith(fontSize: 20),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Feature your song, app, or project globally for 24 hours!",
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.5,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _buildLabel("SPOTLIGHT TIER"),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTierChip(1, "SPOT #1", "100 KES"),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: _buildTierChip(2, "SPOT #2", "50 KES")),
                        const SizedBox(width: 8),
                        Expanded(child: _buildTierChip(3, "SPOT #3", "50 KES")),
                      ],
                    ),
                    if (allTaken) ...[
                      const SizedBox(height: 8),
                      const Row(
                        children: [
                          Icon(
                            Icons.hourglass_bottom_rounded,
                            color: AppColors.amberSoft,
                            size: 15,
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'All 3 spots are booked today. New spots open every day.',
                              style: TextStyle(
                                color: AppColors.amberSoft,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    _buildLabel("PROJECT / TRACK / APP NAME"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _titleController,
                      autocorrect: false,
                      keyboardType: TextInputType.name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                      ),
                      decoration: _inputDecoration(
                        "e.g. PULSE Afrobeat Single",
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildLabel("CATEGORY"),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.navySurface.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(AppRadii.chip),
                        border: Border.all(
                          color: AppColors.borderSubtle,
                          width: 1,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedCategory,
                          dropdownColor: AppColors.surfaceRaised,
                          icon: const Icon(
                            Icons.expand_more_rounded,
                            color: AppColors.textSecondary,
                          ),
                          isExpanded: true,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                          ),
                          items: _categories
                              .map(
                                (cat) => DropdownMenuItem(
                                  value: cat,
                                  child: Text(cat),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedCategory = val);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildLabel("FEATURED ARTWORK / LOGO (OPTIONAL)"),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: _isUploading ? null : _pickImage,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 112,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.navySurface.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(AppRadii.chip),
                          border: Border.all(
                            color: rankThemeColor.withValues(alpha: 0.34),
                            width: 1,
                          ),
                          image: _selectedImage != null
                              ? DecorationImage(
                                  image: FileImage(File(_selectedImage!.path)),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: _selectedImage == null
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_photo_alternate_rounded,
                                    color: rankThemeColor,
                                    size: 28,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    "Tap to select featured image",
                                    style: TextStyle(
                                      color: rankThemeColor,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              )
                            : Container(
                                alignment: Alignment.topRight,
                                padding: const EdgeInsets.all(8),
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.edit_rounded,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildLabel("SHORT PITCH / DESCRIPTION"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _shoutoutController,
                      autocorrect: false,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                      ),
                      decoration: _inputDecoration(
                        "e.g. Listen now on Spotify! Drop a review 🎶",
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildLabel("WEBSITE / SPOTIFY / PLAY STORE LINK"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _linkController,
                      autocorrect: false,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                      ),
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration("https://spotify.com/..."),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildLabel("CONTACT EMAIL OR PHONE"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _contactController,
                      autocorrect: false,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitPaidSpotlightByEmail(),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                      ),
                      decoration: _inputDecoration(
                        "e.g. you@email.com or 07xx xxx xxx",
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.danger.withValues(alpha: 0.26),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.danger,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: AppColors.danger,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    SquadPrimaryButton(
                      label: "EMAIL TO FEATURE PROJECT ($_currentPrice)",
                      icon: Icons.email_rounded,
                      isLoading: _isUploading,
                      height: 52,
                      colors: _selectedRank == 1
                          ? const [Color(0xFFFFE0A3), Color(0xFFE79A2C)]
                          : null,
                      onPressed: (_isUploading || allTaken)
                          ? null
                          : _submitPaidSpotlightByEmail,
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          "Cancel",
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTierChip(int rank, String label, String price) {
    final bool isOccupied = _occupiedRanks.contains(rank);
    final bool isSelected = _selectedRank == rank && !isOccupied;
    final Color color = rank == 1
        ? const Color(0xFFF0B454)
        : (rank == 2 ? AppColors.skyAccent : AppColors.tealSoft);

    return SquadPressable(
      onTap: isOccupied
          ? () => setState(
              () => _errorMessage =
                  "Spot #$rank is currently occupied. Pick an open spot!",
            )
          : () => setState(() {
              _selectedRank = rank;
              _errorMessage = null;
            }),
      pressedScale: 0.96,
      semanticLabel: isOccupied ? '$label taken' : '$label $price',
      selected: isSelected,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: AppMotion.reduceMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isOccupied
              ? Colors.white.withValues(alpha: 0.04)
              : (isSelected
                    ? color.withValues(alpha: 0.18)
                    : AppColors.navySurface.withValues(alpha: 0.65)),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(
            color: isOccupied
                ? Colors.white.withValues(alpha: 0.08)
                : (isSelected ? color : Colors.white.withValues(alpha: 0.12)),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: isOccupied
                    ? AppColors.textMuted
                    : (isSelected ? color : AppColors.textPrimary),
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              isOccupied ? "TAKEN" : price,
              style: TextStyle(
                color: isOccupied
                    ? AppColors.danger.withValues(alpha: 0.8)
                    : (isSelected ? AppColors.textPrimary : color),
                fontWeight: FontWeight.w600,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
      filled: true,
      fillColor: AppColors.navySurface.withValues(alpha: 0.72),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.chip),
        borderSide: BorderSide(color: AppColors.borderSubtle, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.chip),
        borderSide: BorderSide(color: AppColors.borderSubtle, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.chip),
        borderSide: BorderSide(color: AppColors.cyanAccent, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }
}
