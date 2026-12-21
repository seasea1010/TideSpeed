// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'resolve_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ResolveResult _$ResolveResultFromJson(Map<String, dynamic> json) =>
    ResolveResult(
      id: json['id'] as String? ?? "",
      res: Resource.fromJson(json['res'] as Map<String, dynamic>),
      suggestedDownloadDir: json['suggestedDownloadDir'] as String? ?? "",
      duplicates:
          (json['duplicates'] as List<dynamic>?)
              ?.map((e) => DuplicateWarning.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );

Map<String, dynamic> _$ResolveResultToJson(ResolveResult instance) =>
    <String, dynamic>{
      'id': instance.id,
      'res': instance.res.toJson(),
      'suggestedDownloadDir': instance.suggestedDownloadDir,
      'duplicates': instance.duplicates.map((e) => e.toJson()).toList(),
    };

DuplicateWarning _$DuplicateWarningFromJson(Map<String, dynamic> json) =>
    DuplicateWarning(
      taskId: json['taskId'] as String? ?? '',
      taskName: json['taskName'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
    );

Map<String, dynamic> _$DuplicateWarningToJson(DuplicateWarning instance) =>
    <String, dynamic>{
      'taskId': instance.taskId,
      'taskName': instance.taskName,
      'reason': instance.reason,
    };
