import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/soft_exam_enums.dart';
import '../../data/models/soft_exam_models.dart';
import '../../domain/soft_exam_repository.dart';
import '../../utils/soft_exam_error.dart';
import '../../utils/soft_exam_format.dart';
import '../../utils/soft_exam_theme.dart';
import '../../utils/soft_exam_toast.dart';

/// 论文作答表单：练习模式与模拟考试共用，内部负责加载 / 保存 / 提交。
class SeEssayForm extends StatefulWidget {
  const SeEssayForm({
    super.key,
    required this.repository,
    required this.question,
    this.batchNo,
    this.initialEssayId,
    this.initialEssay,
    this.readOnly = false,
    this.onSaved,
  });

  final SoftExamRepository repository;
  final SeQuestion question;
  final String? batchNo;
  final int? initialEssayId;
  final SeEssayDetail? initialEssay;
  final bool readOnly;
  final void Function(int id, int status)? onSaved;

  @override
  State<SeEssayForm> createState() => _SeEssayFormState();
}

class _SeEssayFormState extends State<SeEssayForm> {
  late final TextEditingController _titleController;
  late final TextEditingController _abstractController;
  late final TextEditingController _contentController;

  SeEssayDetail? _essay;
  int? _essayId;
  int? _status;
  bool _loadingDetail = false;
  bool _busy = false;
  String? _loadError;

  bool get _locked =>
      widget.readOnly || _status == SeEssayStatus.reviewed;

  @override
  void initState() {
    super.initState();
    final SeEssayDetail? essay = widget.initialEssay;
    _titleController = TextEditingController(text: essay?.title ?? '');
    _abstractController = TextEditingController(
      text: essay?.abstractText ?? '',
    );
    _contentController = TextEditingController(text: essay?.content ?? '');
    _contentController.addListener(_onContentChanged);
    if (essay != null) {
      _essay = essay;
      _essayId = essay.id;
      _status = essay.status;
    } else if (widget.initialEssayId != null) {
      _essayId = widget.initialEssayId;
      _loadingDetail = true;
      _loadExisting(widget.initialEssayId!);
    }
  }

  @override
  void dispose() {
    _contentController
      ..removeListener(_onContentChanged)
      ..dispose();
    _titleController.dispose();
    _abstractController.dispose();
    super.dispose();
  }

  void _onContentChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadExisting(int id) async {
    try {
      final SeEssayDetail? essay = await widget.repository.getEssayDetail(id);
      if (!mounted) return;
      if (essay == null) {
        setState(() {
          _loadingDetail = false;
          _loadError = '论文不存在或无权访问';
        });
        return;
      }
      _applyEssay(essay);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingDetail = false;
        _loadError = seErrorText(error);
      });
    }
  }

  void _applyEssay(SeEssayDetail essay) {
    _titleController.text = essay.title ?? '';
    _abstractController.text = essay.abstractText ?? '';
    _contentController.text = essay.content ?? '';
    setState(() {
      _essay = essay;
      _essayId = essay.id;
      _status = essay.status;
      _loadingDetail = false;
      _loadError = null;
    });
  }

  int get _wordCount =>
      _contentController.text.replaceAll(RegExp(r'\s+'), '').length;

  @override
  Widget build(BuildContext context) {
    if (_loadingDetail) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: Center(child: CupertinoActivityIndicator(radius: 14)),
      );
    }
    if (_loadError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: <Widget>[
            Text(
              _loadError!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: SePalette.subInk),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                final int? id = _essayId;
                if (id == null) return;
                setState(() {
                  _loadingDetail = true;
                  _loadError = null;
                });
                _loadExisting(id);
              },
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildPrompt(),
        const SizedBox(height: 16),
        _buildFieldLabel('论文标题'),
        TextField(
          controller: _titleController,
          enabled: !_locked,
          maxLength: 120,
          style: const TextStyle(fontSize: 15),
          decoration: _inputDecoration('请输入论文标题'),
        ),
        const SizedBox(height: 10),
        _buildFieldLabel('摘要'),
        TextField(
          controller: _abstractController,
          enabled: !_locked,
          maxLength: 500,
          minLines: 3,
          maxLines: 5,
          style: const TextStyle(fontSize: 14, height: 1.6),
          decoration: _inputDecoration('简要说明论文主题、结构与结论'),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            _buildFieldLabel('正文'),
            const Spacer(),
            Text(
              '$_wordCount 字',
              style: const TextStyle(
                fontSize: 12,
                color: SePalette.subInk,
              ),
            ),
          ],
        ),
        TextField(
          controller: _contentController,
          enabled: !_locked,
          minLines: 12,
          maxLines: 40,
          style: const TextStyle(fontSize: 14, height: 1.75),
          decoration: _inputDecoration('建议按项目背景、问题分析、解决方案、实践效果展开'),
        ),
        if (_status != null) ...<Widget>[
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              SeTag(
                SeEssayStatus.label(_status!),
                color: _status == SeEssayStatus.reviewed
                    ? SePalette.success
                    : _status == SeEssayStatus.submitted
                    ? SePalette.primary
                    : SePalette.subInk,
              ),
              if (_status == SeEssayStatus.reviewed) ...<Widget>[
                const SizedBox(width: 8),
                SeTag(
                  '${seFormatScore(_essay?.score)} 分',
                  color: SePalette.success,
                  icon: Icons.workspace_premium_outlined,
                ),
              ],
            ],
          ),
        ],
        if (_status == SeEssayStatus.reviewed) ...<Widget>[
          const SizedBox(height: 14),
          _buildReview(),
        ],
        if (!_locked) ...<Widget>[
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => _save(SeEssayStatus.draft),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('保存草稿'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _busy ? null : _confirmSubmit,
                  style: FilledButton.styleFrom(
                    backgroundColor: SePalette.primary,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _status == SeEssayStatus.submitted ? '重新提交' : '提交论文',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPrompt() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SePalette.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                '论文题目',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: SePalette.primary,
                ),
              ),
              const Spacer(),
              if (widget.question.score > 0)
                SeTag(
                  '${seFormatScore(widget.question.score)} 分',
                  color: SePalette.primary,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.question.stem,
            style: const TextStyle(
              fontSize: 15,
              height: 1.65,
              fontWeight: FontWeight.w500,
              color: SePalette.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReview() {
    final SeEssayDetail? essay = _essay;
    final String comment = essay?.reviewComment?.trim() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SePalette.successSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '评阅结果',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: SePalette.success,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            comment.isEmpty ? '评阅完成，暂无评语。' : comment,
            style: const TextStyle(
              fontSize: 14,
              height: 1.65,
              color: SePalette.ink,
            ),
          ),
          if (essay?.reviewer != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '评阅人：${essay!.reviewer}',
              style: const TextStyle(
                fontSize: 12,
                color: SePalette.subInk,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: SePalette.ink,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: SePalette.subInk),
      filled: true,
      fillColor: Colors.white,
      counterText: '',
      contentPadding: const EdgeInsets.all(12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SePalette.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SePalette.primary, width: 1.4),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SePalette.line),
      ),
    );
  }

  Future<void> _confirmSubmit() async {
    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext context) => CupertinoAlertDialog(
        title: const Text('提交论文'),
        content: const Text('提交后仍可在评分前修改，确认提交吗？'),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('提交'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _save(SeEssayStatus.submitted);
  }

  Future<void> _save(int status) async {
    final String title = _titleController.text.trim();
    final String content = _contentController.text.trim();
    if (status == SeEssayStatus.submitted) {
      if (title.isEmpty) {
        seToast(context, '请先填写论文标题');
        return;
      }
      if (content.isEmpty) {
        seToast(context, '请先填写论文正文');
        return;
      }
    }

    setState(() => _busy = true);
    try {
      final int id = await widget.repository.saveEssay(
        questionId: widget.question.id,
        title: title,
        abstractText: _abstractController.text.trim(),
        content: content,
        status: status,
        id: _essayId,
        batchNo: widget.batchNo,
      );
      if (!mounted) return;
      if (id <= 0) {
        seToast(context, '保存失败，请稍后重试');
        return;
      }
      setState(() {
        _essayId = id;
        _status = status;
      });
      widget.onSaved?.call(id, status);
      seToast(
        context,
        status == SeEssayStatus.draft ? '草稿已保存' : '论文已提交',
        success: true,
      );
    } on Object catch (error) {
      if (mounted) seToast(context, seErrorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
