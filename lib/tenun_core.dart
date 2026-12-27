// Public Apache/free-tier API surface for Tenun.
//
// This barrel is intentionally narrower than `tenun.dart`. It exposes the
// core rendering/JSON pipeline and standard chart families. Commercial
// financial, statistical, enterprise, export, large-data, and advanced
// interaction APIs should be consumed from `package:tenun_pro/tenun_pro.dart`.

// Renderer-neutral monitoring contracts.
export 'core/monitoring_metric.dart';
export 'core/monitoring_metric_window.dart';

// Core config exports.
export 'core/base_config.dart';
export 'core/chart_api_contract.dart';
export 'core/chart_api_fields.dart';
export 'core/chart_api_options.dart';
export 'core/chart_api_surface.dart';
export 'core/chart_async_processor.dart';
export 'core/chart_builder.dart';
export 'core/chart_cache.dart';
export 'core/chart_config_validator.dart';
export 'core/chart_controller.dart';
export 'core/chart_data_processor.dart';
export 'core/chart_data_signature.dart';
export 'core/chart_data_value_reader.dart';
export 'core/chart_sample.dart';
export 'core/chart_diagnostic_fallback_fields.dart';
export 'core/chart_error_boundary.dart';
export 'core/chart_formatters.dart';
export 'core/chart_json_option_completion.dart';
export 'core/chart_json_option_completions.dart';
export 'core/chart_json_option_field_reference.dart';
export 'core/chart_json_option_patch_report.dart';
export 'core/chart_json_option_paths.dart';
export 'core/chart_json_option_schemas.dart';
export 'core/chart_json_option_value_hint.dart';
export 'core/chart_model.dart';
export 'core/chart_numeric_scale.dart';
export 'core/chart_payload_doctor.dart';
export 'core/chart_payload_normalization_fields.dart';
export 'core/chart_registry.dart';
export 'core/chart_render_pipeline.dart';
export 'core/chart_runtime_diagnostics.dart';
export 'core/chart_runtime_policy_fields.dart';
export 'core/chart_theme.dart';
export 'core/chart_type.dart';
export 'core/chart_viewport_culling.dart';
export 'core/chart_widget_api_contract.dart';
export 'core/data_sampler.dart';
export 'core/data_shape_adapter.dart';
export 'core/grid.dart';
export 'core/label.dart';
export 'core/legend.dart';
export 'core/picture_cache.dart';
export 'core/series.dart';
export 'core/tenun_options.dart';
export 'core/text_style.dart';
export 'core/title.dart';
export 'core/toolbox_feature.dart';
export 'core/tooltip.dart';
export 'core/utils/helper.dart';
export 'core/xyaxis.dart';
export 'core/zoom/chart_zoom_chart_widget.dart';
export 'core/zoom/chart_zoom_state.dart';
export 'core/zoom/chart_zoom_viewport.dart';
export 'core/chart_sync_group.dart';
export 'core/chart_export.dart';
export 'core/chart_export_job.dart';
export 'core/chart_export_archive.dart';
export 'core/chart_export_capability.dart';
export 'core/chart_animation_system.dart';
export 'core/chart_animation_policy.dart';
export 'core/chart_animation_visibility.dart';
export 'core/chart_export_delivery.dart';
export 'core/chart_export_filename.dart';
export 'core/chart_export_format.dart';
export 'core/chart_export_job_manifest.dart';
export 'core/chart_export_manifest.dart';
export 'core/chart_export_summary.dart';

// Core registry.
export 'registry/chart_api_contract_mapping.dart';
export 'registry/chart_family_manifest.dart';
export 'registry/chart_family_showcase_coverage.dart';
export 'registry/chart_export_controls.dart';
export 'registry/registry_tools_core.dart';

// Core widgets.
export 'widget/chart_diagnostic_fallback.dart';
export 'widget/chart_diagnostic_fallback_options.dart';
export 'widget/tenun_widget.dart';
export 'widget/exportable_tenun_chart.dart';
