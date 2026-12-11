# Hasil eksekusi QA RANAH

Dibuat dari hasil runner pada Minggu, 06 Desember 2026 pukul 16.57 WIB. Setiap PASS berarti assertion pada test tersebut terpenuhi, bukan klaim bahwa semua kondisi perangkat nyata terverifikasi. Laporan memakai artifact terbaru yang tersedia per kategori. Jalankan npm test untuk memperbarui seluruh kategori dalam satu putaran.

| Kategori | Total | PASS | FAIL | SKIP / belum selesai |
| --- | ---: | ---: | ---: | ---: |
| API | 141 | 141 | 0 | 0 |
| Shared | 241 | 241 | 0 | 0 |
| Web | 146 | 137 | 0 | 9 |
| Mobile | 83 | 82 | 0 | 1 |
| E2E | 28 | 28 | 0 | 0 |

Total: 639; PASS: 629; FAIL: 0.

## Hasil per skenario

ID berikut merujuk urutan hasil runner. Input dan expected result khusus tercantum dalam TEST_CASES.md dan assertion di source test.

| ID | Fitur / skenario test | Actual result | Status |
| --- | --- | --- | --- |
| API-001 | Tests.Unit.ExampleTest test_that_true_is_true | Assertion terpenuhi | PASS |
| API-002 | Tests.Unit.MagmaHtmlParserTest test_activity_listing_parses_the_sanitized_real_capture | Assertion terpenuhi | PASS |
| API-003 | Tests.Unit.MagmaHtmlParserTest test_hyphenated_volcano_names_are_not_split_into_the_province | Assertion terpenuhi | PASS |
| API-004 | Tests.Unit.MagmaHtmlParserTest test_incomplete_empty_and_changed_activity_pages_are_rejected | Assertion terpenuhi | PASS |
| API-005 | Tests.Unit.MagmaHtmlParserTest test_report_detail_extracts_observation_period_and_valid_coordinates | Assertion terpenuhi | PASS |
| API-006 | Tests.Unit.MagmaHtmlParserTest test_report_cards_expose_complete_recommendations_and_observations | Assertion terpenuhi | PASS |
| API-007 | Tests.Unit.MagmaHtmlParserTest test_empty_recommendation_does_not_consume_the_following_section | Assertion terpenuhi | PASS |
| API-008 | Tests.Unit.MagmaHtmlParserTest test_invalid_or_changed_detail_is_rejected_and_bad_coordinates_ignored | Assertion terpenuhi | PASS |
| API-009 | Tests.Feature.BeritaApiTest test_index_returns_published_dated_news_in_publication_order | Assertion terpenuhi | PASS |
| API-010 | Tests.Feature.BeritaApiTest test_index_returns_empty_list_when_no_news_is_published | Assertion terpenuhi | PASS |
| API-011 | Tests.Feature.BeritaApiTest test_detail_returns_published_news_and_nullable_fields | Assertion terpenuhi | PASS |
| API-012 | Tests.Feature.BeritaApiTest test_local_image_paths_use_the_api_request_host_for_phone_clients | Assertion terpenuhi | PASS |
| API-013 | Tests.Feature.BeritaApiTest test_local_image_endpoint_streams_public_image_with_web_cors | Assertion terpenuhi | PASS |
| API-014 | Tests.Feature.BeritaApiTest test_detail_hides_missing_draft_and_future_news | Assertion terpenuhi | PASS |
| API-015 | Tests.Feature.BmkgForecastTest test_valid_forecast_is_normalized_cached_and_returned_by_allowlisted_api | Assertion terpenuhi | PASS |
| API-016 | Tests.Feature.BmkgForecastTest test_unverified_or_non_sumbar_adm4_is_not_fetched_or_exposed | Assertion terpenuhi | PASS |
| API-017 | Tests.Feature.BmkgForecastTest test_source_location_mismatch_fails_and_preserves_previous_cache | Assertion terpenuhi | PASS |
| API-018 | Tests.Feature.BmkgForecastTest test_expired_intervals_are_not_returned_as_upcoming_forecast | Assertion terpenuhi | PASS |
| API-019 | Tests.Feature.BmkgForecastTest test_local_forecast_datetime_without_offset_uses_configured_jakarta_timezone | Assertion terpenuhi | PASS |
| API-020 | Tests.Feature.BmkgForecastTest test_invalid_adm4_configuration_is_excluded | Assertion terpenuhi | PASS |
| API-021 | Tests.Feature.BmkgForecastTest test_command_marks_all_failed_forecast_areas_as_failed_not_partial | Assertion terpenuhi | PASS |
| API-022 | Tests.Feature.BmkgForecastTest test_successful_sync_clears_failure_count_from_previous_partial_sync | Assertion terpenuhi | PASS |
| API-023 | Tests.Feature.BmkgForecastTest test_official_bmkg_weather_page_can_provenance_a_verified_pilot_area | Assertion terpenuhi | PASS |
| API-024 | Tests.Feature.BmkgForecastTest test_weather_areas_api_returns_the_configured_pilot_contract | Assertion terpenuhi | PASS |
| API-025 | Tests.Feature.BmkgForecastTest test_missing_live_cache_is_reported_as_unavailable_not_as_empty_successful_forecast | Assertion terpenuhi | PASS |
| API-026 | Tests.Feature.BmkgInformationTest test_quake_feeds_import_sumbar_impacts_only_with_valid_coordinates_and_deduplicate | Assertion terpenuhi | PASS |
| API-027 | Tests.Feature.BmkgInformationTest test_repeated_quake_source_id_updates_one_record_instead_of_duplicating | Assertion terpenuhi | PASS |
| API-028 | Tests.Feature.BmkgInformationTest test_explicit_no_tsunami_potential_is_not_classified_as_tsunami | Assertion terpenuhi | PASS |
| API-029 | Tests.Feature.BmkgInformationTest test_quake_filter_requires_a_named_sumbar_locality_and_validates_coordinates | Assertion terpenuhi | PASS |
| API-030 | Tests.Feature.BmkgInformationTest test_m5_recent_feed_is_imported_and_keeps_its_real_source_url | Assertion terpenuhi | PASS |
| API-031 | Tests.Feature.BmkgInformationTest test_empty_quake_feed_does_not_delete_existing_server_data | Assertion terpenuhi | PASS |
| API-032 | Tests.Feature.BmkgInformationTest test_cap_warning_is_imported_for_sumbar_districts_and_expiry_is_enforced | Assertion terpenuhi | PASS |
| API-033 | Tests.Feature.BmkgInformationTest test_valid_weather_feed_without_active_padang_alerts_archives_but_preserves_saved_alert | Assertion terpenuhi | PASS |
| API-034 | Tests.Feature.BmkgInformationTest test_api_never_returns_expired_or_unbounded_warning_records | Assertion terpenuhi | PASS |
| API-035 | Tests.Feature.BmkgInformationTest test_notification_api_includes_source_metadata_for_active_warning | Assertion terpenuhi | PASS |
| API-036 | Tests.Feature.BmkgInformationTest test_notification_api_filters_kinds_and_exposes_per_source_sync_status | Assertion terpenuhi | PASS |
| API-037 | Tests.Feature.BmkgInformationTest test_cap_cancellation_archives_the_referenced_alert | Assertion terpenuhi | PASS |
| API-038 | Tests.Feature.BmkgInformationTest test_feed_cannot_direct_cap_fetch_to_an_untrusted_host | Assertion terpenuhi | PASS |
| API-039 | Tests.Feature.BmkgInformationTest test_http_failure_is_reported_by_command_and_retains_existing_data | Assertion terpenuhi | PASS |
| API-040 | Tests.Feature.BmkgInformationTest test_timeout_is_reported_separately_from_http_status_failure | Assertion terpenuhi | PASS |
| API-041 | Tests.Feature.BmkgInformationTest test_invalid_json_is_logged_as_source_parse_failure_and_does_not_delete_data | Assertion terpenuhi | PASS |
| API-042 | Tests.Feature.BmkgInformationTest test_invalid_sumbar_earthquake_record_fails_before_writing_any_feed_data | Assertion terpenuhi | PASS |
| API-043 | Tests.Feature.BmkgInformationTest test_invalid_cap_xml_is_reported_and_does_not_archive_saved_alerts | Assertion terpenuhi | PASS |
| API-044 | Tests.Feature.BnpbArchiveImportTest test_archive_is_served_even_if_old_media_settings_remain_enabled | Assertion terpenuhi | PASS |
| API-045 | Tests.Feature.BnpbArchiveImportTest test_curated_bnpb_csv_imports_once_and_publishes_records_to_the_normal_api | Assertion terpenuhi | PASS |
| API-046 | Tests.Feature.ExampleTest test_the_application_returns_a_successful_response | Assertion terpenuhi | PASS |
| API-047 | Tests.Feature.GunungApiTest test_index_returns_only_active_gunung_and_flutter_list_fields | Assertion terpenuhi | PASS |
| API-048 | Tests.Feature.GunungApiTest test_detail_returns_gunung_and_related_reports_in_defined_order | Assertion terpenuhi | PASS |
| API-049 | Tests.Feature.GunungApiTest test_detail_without_reports_and_with_nullable_gunung_fields_is_valid | Assertion terpenuhi | PASS |
| API-050 | Tests.Feature.GunungApiTest test_detail_serializes_nullable_report_fields_without_error | Assertion terpenuhi | PASS |
| API-051 | Tests.Feature.GunungApiTest test_detail_returns_not_found_for_missing_or_inactive_gunung | Assertion terpenuhi | PASS |
| API-052 | Tests.Feature.HazardSpatialAnalysisTest test_point_intersects_returns_every_matching_krb_feature_and_source_metadata | Assertion terpenuhi | PASS |
| API-053 | Tests.Feature.HazardSpatialAnalysisTest test_no_intersection_is_no_data_and_never_reported_as_safe | Assertion terpenuhi | PASS |
| API-054 | Tests.Feature.HazardSpatialAnalysisTest test_coordinates_outside_the_published_layer_extent_do_not_call_big | Assertion terpenuhi | PASS |
| API-055 | Tests.Feature.HazardSpatialAnalysisTest test_invalid_coordinates_are_rejected_before_any_external_request | Assertion terpenuhi | PASS |
| API-056 | Tests.Feature.HazardSpatialAnalysisTest test_upstream_failure_returns_neutral_service_error_without_logging_coordinates | Assertion terpenuhi | PASS |
| API-057 | Tests.Feature.HazardSpatialAnalysisTest test_malformed_feature_makes_the_analysis_indeterminate | Assertion terpenuhi | PASS |
| API-058 | Tests.Feature.InaRiskRasterAnalysisTest test_valid_tsunami_pixel_is_returned_without_an_unverified_class_while_flood_can_fail_independently | Assertion terpenuhi | PASS |
| API-059 | Tests.Feature.InaRiskRasterAnalysisTest test_zero_is_a_valid_pixel_value_and_nodata_is_not_a_low_class | Assertion terpenuhi | PASS |
| API-060 | Tests.Feature.InaRiskRasterAnalysisTest test_valid_flood_pixel_is_kept_when_tsunami_service_fails_and_krb_still_returns | Assertion terpenuhi | PASS |
| API-061 | Tests.Feature.InaRiskRasterAnalysisTest test_invalid_range_and_arcgis_http_200_error_are_not_classified | Assertion terpenuhi | PASS |
| API-062 | Tests.Feature.InaRiskRasterAnalysisTest test_invalid_json_and_timeout_are_isolated_to_the_affected_category | Assertion terpenuhi | PASS |
| API-063 | Tests.Feature.InaRiskRasterAnalysisTest test_point_outside_raster_extents_is_not_queried_and_not_reported_safe | Assertion terpenuhi | PASS |
| API-064 | Tests.Feature.InaRiskRasterAnalysisTest test_earthquake_index_uses_bnpb_identify_metadata_and_wgs84_xy_order | Assertion terpenuhi | PASS |
| API-065 | Tests.Feature.InaRiskRasterAnalysisTest test_earthquake_zero_is_valid_but_nodata_is_not_classified | Assertion terpenuhi | PASS |
| API-066 | Tests.Feature.InaRiskRasterAnalysisTest test_earthquake_failure_does_not_remove_other_hazard_results | Assertion terpenuhi | PASS |
| API-067 | Tests.Feature.InaRiskRasterAnalysisTest test_earthquake_timeout_is_isolated_from_other_categories | Assertion terpenuhi | PASS |
| API-068 | Tests.Feature.InaRiskRasterAnalysisTest test_earthquake_http_503_is_isolated_from_other_categories | Assertion terpenuhi | PASS |
| API-069 | Tests.Feature.InaRiskRasterAnalysisTest test_shared_analysis_endpoint_retains_its_rate_limit | Assertion terpenuhi | PASS |
| API-070 | Tests.Feature.MagmaAllReportsTest test_all_69_reports_are_filled_once_and_legacy_lewotobi_id_is_preserved | Assertion terpenuhi | PASS |
| API-071 | Tests.Feature.MagmaAllReportsTest test_unavailable_recommendations_and_wrong_names_are_not_invented_or_saved_as_other_volcanoes | Assertion terpenuhi | PASS |
| API-072 | Tests.Feature.MagmaAllReportsTest test_http_429_halts_remaining_requests_and_blocks_both_command_modes | Assertion terpenuhi | PASS |
| API-073 | Tests.Feature.MagmaAllReportsTest test_http_403_stops_the_batch_without_fetching_the_next_volcano | Assertion terpenuhi | PASS |
| API-074 | Tests.Feature.MagmaAllReportsTest test_manual_fill_is_not_blocked_by_the_separate_status_schedule_cooldown | Assertion terpenuhi | PASS |
| API-075 | Tests.Feature.MagmaAllReportsTest test_conflicting_modes_are_rejected_before_any_request | Assertion terpenuhi | PASS |
| API-076 | Tests.Feature.MagmaSynchronizationTest test_fixture_listing_updates_existing_row_without_duplicates_and_is_available_from_api | Assertion terpenuhi | PASS |
| API-077 | Tests.Feature.MagmaSynchronizationTest test_activity_status_change_is_notified_with_source_capture_time_only | Assertion terpenuhi | PASS |
| API-078 | Tests.Feature.MagmaSynchronizationTest test_sanitized_actual_page_excerpt_is_persisted_and_exposed_by_the_normal_api | Assertion terpenuhi | PASS |
| API-079 | Tests.Feature.MagmaSynchronizationTest test_http_429_preserves_the_last_saved_volcano_status | Assertion terpenuhi | PASS |
| API-080 | Tests.Feature.MagmaSynchronizationTest test_http_403_preserves_the_last_saved_volcano_status | Assertion terpenuhi | PASS |
| API-081 | Tests.Feature.MagmaSynchronizationTest test_incomplete_source_html_does_not_partially_update_existing_records | Assertion terpenuhi | PASS |
| API-082 | Tests.Feature.MagmaSynchronizationTest test_sync_command_respects_the_frequency_cooldown_without_sending_requests | Assertion terpenuhi | PASS |
| API-083 | Tests.Feature.MagmaSynchronizationTest test_one_signed_detail_is_deduplicated_and_publication_is_separate_from_fetch_time | Assertion terpenuhi | PASS |
| API-084 | Tests.Feature.MagmaSynchronizationTest test_verified_magma_report_creates_one_feed_record_only_when_status_changed | Assertion terpenuhi | PASS |
| API-085 | Tests.Feature.NominatimReverseGeocodingTest test_it_returns_a_single_reverse_geocode_response_and_caches_it | Assertion terpenuhi | PASS |
| API-086 | Tests.Feature.NominatimReverseGeocodingTest test_invalid_coordinates_are_rejected_without_contacting_nominatim | Assertion terpenuhi | PASS |
| API-087 | Tests.Feature.NominatimReverseGeocodingTest test_nominatim_rate_limit_is_returned_and_sets_a_short_cooldown | Assertion terpenuhi | PASS |
| API-088 | Tests.Feature.NotificationFeedTest test_feed_only_returns_recent_sumbar_bmkg_events_and_active_warnings | Assertion terpenuhi | PASS |
| API-089 | Tests.Feature.NotificationFeedTest test_feed_excludes_drafts_and_future_source_times | Assertion terpenuhi | PASS |
| API-090 | Tests.Feature.NotificationFeedTest test_local_web_origin_can_read_notification_feed_cross_origin | Assertion terpenuhi | PASS |
| API-091 | Tests.Feature.OsmAssemblyPointApiTest test_it_returns_the_two_osm_features_with_their_original_geometry_and_unverified_status | Assertion terpenuhi | PASS |
| API-092 | Tests.Feature.OsmAssemblyPointApiTest test_it_rejects_invalid_or_unclosed_geojson_polygons | Assertion terpenuhi | PASS |
| API-093 | Tests.Feature.PengaduanApiTest test_valid_complaint_is_saved_and_response_omits_reporter_details | Assertion terpenuhi | PASS |
| API-094 | Tests.Feature.PengaduanApiTest test_valid_photo_is_stored_privately_and_linked_to_complaint | Assertion terpenuhi | PASS |
| API-095 | Tests.Feature.PengaduanApiTest test_non_image_or_excessive_photo_attachments_are_rejected | Assertion terpenuhi | PASS |
| API-096 | Tests.Feature.PengaduanApiTest test_required_fields_and_consent_are_validated_without_saving | Assertion terpenuhi | PASS |
| API-097 | Tests.Feature.PengaduanApiTest test_invalid_category_and_coordinates_are_rejected | Assertion terpenuhi | PASS |
| API-098 | Tests.Feature.PengaduanApiTest test_public_read_route_is_not_available | Assertion terpenuhi | PASS |
| API-099 | Tests.Feature.PengaduanApiTest test_submission_rate_limit_rejects_sixth_request_in_a_minute | Assertion terpenuhi | PASS |
| API-100 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "name too long" | Assertion terpenuhi | PASS |
| API-101 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "name whitespace" | Assertion terpenuhi | PASS |
| API-102 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "name wrong type" | Assertion terpenuhi | PASS |
| API-103 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "phone without digits" | Assertion terpenuhi | PASS |
| API-104 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "phone too short" | Assertion terpenuhi | PASS |
| API-105 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "phone wrong type" | Assertion terpenuhi | PASS |
| API-106 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "phone letters" | Assertion terpenuhi | PASS |
| API-107 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "phone misplaced plus" | Assertion terpenuhi | PASS |
| API-108 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "phone too long" | Assertion terpenuhi | PASS |
| API-109 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "location too long" | Assertion terpenuhi | PASS |
| API-110 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "description too short" | Assertion terpenuhi | PASS |
| API-111 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "description too long" | Assertion terpenuhi | PASS |
| API-112 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "latitude unpaired" | Assertion terpenuhi | PASS |
| API-113 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "longitude unpaired" | Assertion terpenuhi | PASS |
| API-114 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "unknown category" | Assertion terpenuhi | PASS |
| API-115 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "consent refused" | Assertion terpenuhi | PASS |
| API-116 | Tests.Feature.PengaduanValidationTest test_invalid_input_returns_422_without_persisting with data set "invalid retry key" | Assertion terpenuhi | PASS |
| API-117 | Tests.Feature.PengaduanValidationTest test_boundary_values_and_paired_coordinates_are_saved | Assertion terpenuhi | PASS |
| API-118 | Tests.Feature.PengaduanValidationTest test_validation_messages_are_specific_and_indonesian | Assertion terpenuhi | PASS |
| API-119 | Tests.Feature.PengaduanValidationTest test_retry_returns_the_same_receipt_without_duplicating_private_photos | Assertion terpenuhi | PASS |
| API-120 | Tests.Feature.PengaduanValidationTest test_same_key_with_changed_data_returns_409 | Assertion terpenuhi | PASS |
| API-121 | Tests.Feature.PengaduanValidationTest test_database_failure_removes_uploaded_photo_and_allows_retry | Assertion terpenuhi | PASS |
| API-122 | Tests.Feature.PengaduanValidationTest test_oversized_photo_is_rejected_without_writes | Assertion terpenuhi | PASS |
| API-123 | Tests.Feature.PengaduanValidationTest test_server_owned_fields_cannot_be_injected_and_identity_is_private | Assertion terpenuhi | PASS |
| API-124 | Tests.Feature.RouteSimulationApiTest test_point_route_uses_lon_lat_order_and_returns_valid_geojson_distance_and_disclaimers | Assertion terpenuhi | PASS |
| API-125 | Tests.Feature.RouteSimulationApiTest test_polygon_cannot_be_used_as_an_entrance_and_does_not_call_ors | Assertion terpenuhi | PASS |
| API-126 | Tests.Feature.RouteSimulationApiTest test_missing_server_key_disables_routing_without_external_request | Assertion terpenuhi | PASS |
| API-127 | Tests.Feature.RouteSimulationApiTest test_missing_osm_destination_is_rejected | Assertion terpenuhi | PASS |
| API-128 | Tests.Feature.RouteSimulationApiTest test_invalid_origin_is_rejected_before_calling_ors | Assertion terpenuhi | PASS |
| API-129 | Tests.Feature.RouteSimulationApiTest test_no_route_from_ors_is_returned_as_a_clear_no_route_result | Assertion terpenuhi | PASS |
| API-130 | Tests.Feature.RouteSimulationApiTest test_invalid_linestring_and_invalid_distance_never_return_a_route | Assertion terpenuhi | PASS |
| API-131 | Tests.Feature.RouteSimulationApiTest test_ors_timeout_and_rate_limit_are_reported_without_retry | Assertion terpenuhi | PASS |
| API-132 | Tests.Feature.RouteSimulationApiTest test_valhalla_provider_normalizes_polyline6_distance_and_duration | Assertion terpenuhi | PASS |
| API-133 | Tests.Feature.RouteSimulationApiTest test_polyline6_decoder_preserves_precision_and_geojson_axis_order | Assertion terpenuhi | PASS |
| API-134 | Tests.Feature.RouteSimulationApiTest test_sanitized_powershell_live_response_fixture_decodes | Assertion terpenuhi | PASS |
| API-135 | Tests.Feature.RouteSimulationApiTest test_valhalla_rate_limit_and_invalid_shape_are_handled | Assertion terpenuhi | PASS |
| API-136 | Tests.Feature.RouteSimulationApiTest test_valhalla_invalid_shape_is_rejected | Assertion terpenuhi | PASS |
| API-137 | Tests.Feature.WebApiCorsTest test_local_web_origin_can_preflight_public_get_endpoints | Assertion terpenuhi | PASS |
| API-138 | Tests.Feature.WebApiCorsTest test_unconfigured_origin_is_not_granted_cors_access | Assertion terpenuhi | PASS |
| API-139 | Tests.Feature.WebApiCorsTest test_loopback_web_origin_can_use_an_unconfigured_development_port | Assertion terpenuhi | PASS |
| API-140 | Tests.Feature.WebApiCorsTest test_local_web_origin_can_preflight_complaint_submission | Assertion terpenuhi | PASS |
| API-141 | Tests.Feature.WebApiCorsTest test_local_web_origin_can_preflight_hazard_analysis | Assertion terpenuhi | PASS |
| SHARED-001 | phone format 12345678 | Assertion terpenuhi | PASS |
| SHARED-002 | phone format +62 812-3456-7890 | Assertion terpenuhi | PASS |
| SHARED-003 | phone format (invalid) | Assertion terpenuhi | PASS |
| SHARED-004 | rejects invalid phone  | Assertion terpenuhi | PASS |
| SHARED-005 | rejects invalid phone 1234567 | Assertion terpenuhi | PASS |
| SHARED-006 | rejects invalid phone abc08123456789 | Assertion terpenuhi | PASS |
| SHARED-007 | rejects invalid phone 0812+3456789 | Assertion terpenuhi | PASS |
| SHARED-008 | rejects invalid phone +().- | Assertion terpenuhi | PASS |
| SHARED-009 | rejects invalid phone 1111111111111111111111111111111 | Assertion terpenuhi | PASS |
| SHARED-010 | names and locations use database length boundaries | Assertion terpenuhi | PASS |
| SHARED-011 | description boundaries include trimmed input and Unicode | Assertion terpenuhi | PASS |
| SHARED-012 | retry key stays stable until data changes or success is confirmed | Assertion terpenuhi | PASS |
| SHARED-013 | failed storage keeps editor values for a successful retry | Assertion terpenuhi | PASS |
| SHARED-014 | contact form validates, saves aliases, searches, favorites, edits and deletes | Assertion terpenuhi | PASS |
| SHARED-015 | device picker shares only selected contact and still requires Save | Assertion terpenuhi | PASS |
| SHARED-016 | contact editor and category controls reflow at 200 percent text | Assertion terpenuhi | PASS |
| SHARED-017 | dialer failure provides copyable number instead of reporting connection | Assertion terpenuhi | PASS |
| SHARED-018 | background during unprotected read preserves loaded contacts before mutation | Assertion terpenuhi | PASS |
| SHARED-019 | background before privacy status resolves permits safe loading retry | Assertion terpenuhi | PASS |
| SHARED-020 | different local app containers isolate contacts without accounts | Assertion terpenuhi | PASS |
| SHARED-021 | restart in same local container preserves contacts and protection defaults off | Assertion terpenuhi | PASS |
| SHARED-022 | delete all removes only additional contacts and their favorites | Assertion terpenuhi | PASS |
| SHARED-023 | failed bulk deletion preserves persisted and visible contacts | Assertion terpenuhi | PASS |
| SHARED-024 | cancelled credential confirmation cannot activate protection | Assertion terpenuhi | PASS |
| SHARED-025 | locked store hides names aliases favorites and blocks mutations while official contacts stay accessible | Assertion terpenuhi | PASS |
| SHARED-026 | unlock requires successful device authentication and relock invalidates private call targets | Assertion terpenuhi | PASS |
| SHARED-027 | foreground protection relocks after two minutes | Assertion terpenuhi | PASS |
| SHARED-028 | disabling protection requires authentication and retains data | Assertion terpenuhi | PASS |
| SHARED-029 | corrupt payload and native errors do not expose sensitive data in application logs | Assertion terpenuhi | PASS |
| SHARED-030 | locking clears search input and closes an editor containing private data | Assertion terpenuhi | PASS |
| SHARED-031 | locking dismisses a manual phone dialog and prevents its stale confirmation | Assertion terpenuhi | PASS |
| SHARED-032 | bulk deletion requires confirmation and supports cancellation at enlarged text | Assertion terpenuhi | PASS |
| SHARED-033 | voice cannot bypass initial private-contact lock | Assertion terpenuhi | PASS |
| SHARED-034 | voice cannot bypass subsequent private-contact lock | Assertion terpenuhi | PASS |
| SHARED-035 | native storage migration verified migration removes plaintext only after readback | Assertion terpenuhi | PASS |
| SHARED-036 | native storage migration failed secure write keeps legacy data | Assertion terpenuhi | PASS |
| SHARED-037 | native storage migration readback mismatch keeps legacy data | Assertion terpenuhi | PASS |
| SHARED-038 | native storage migration native read failure never falls back to plaintext | Assertion terpenuhi | PASS |
| SHARED-039 | native storage migration interrupted cleanup resumes without overwriting newer secure data | Assertion terpenuhi | PASS |
| SHARED-040 | personal CRUD persists normalized numbers across repository restarts offline | Assertion terpenuhi | PASS |
| SHARED-041 | regional user contacts coexist with national and remain unverified | Assertion terpenuhi | PASS |
| SHARED-042 | duplicates remain ambiguous and matches use complete words or exact alias | Assertion terpenuhi | PASS |
| SHARED-043 | favorites persist without editing official data | Assertion terpenuhi | PASS |
| SHARED-044 | owner storage namespaces isolate private contacts | Assertion terpenuhi | PASS |
| SHARED-045 | failed writes preserve current data and concurrent edits do not lose updates | Assertion terpenuhi | PASS |
| SHARED-046 | corrupt data is not silently replaced | Assertion terpenuhi | PASS |
| SHARED-047 | untrusted stored verification flags are discarded | Assertion terpenuhi | PASS |
| SHARED-048 | invalid phone data cannot enter storage | Assertion terpenuhi | PASS |
| SHARED-049 | call confirmation expires, is target-bound and can only be consumed once | Assertion terpenuhi | PASS |
| SHARED-050 | selected contact uses opt-in platform channel on TargetPlatform.android | Assertion terpenuhi | PASS |
| SHARED-051 | selected contact uses opt-in platform channel on TargetPlatform.iOS | Assertion terpenuhi | PASS |
| SHARED-052 | unsupported platform keeps manual entry without accessing contacts | Assertion terpenuhi | PASS |
| SHARED-053 | cancelled contact picker returns no data | Assertion terpenuhi | PASS |
| SHARED-054 | requests actual Indonesian engine locale id-ID | Assertion terpenuhi | PASS |
| SHARED-055 | requests actual Indonesian engine locale id_ID | Assertion terpenuhi | PASS |
| SHARED-056 | requests actual Indonesian engine locale id | Assertion terpenuhi | PASS |
| SHARED-057 | requests actual Indonesian engine locale in-ID | Assertion terpenuhi | PASS |
| SHARED-058 | requests actual Indonesian engine locale in_ID | Assertion terpenuhi | PASS |
| SHARED-059 | requests actual Indonesian engine locale in | Assertion terpenuhi | PASS |
| SHARED-060 | requests actual Indonesian engine locale ID-id | Assertion terpenuhi | PASS |
| SHARED-061 | requests actual Indonesian engine locale IN_id | Assertion terpenuhi | PASS |
| SHARED-062 | requests actual Indonesian engine locale id-Latn-ID | Assertion terpenuhi | PASS |
| SHARED-063 | rejects non-Indonesian or malformed locale ind-ID | Assertion terpenuhi | PASS |
| SHARED-064 | rejects non-Indonesian or malformed locale identity | Assertion terpenuhi | PASS |
| SHARED-065 | rejects non-Indonesian or malformed locale en-ID | Assertion terpenuhi | PASS |
| SHARED-066 | rejects non-Indonesian or malformed locale idX | Assertion terpenuhi | PASS |
| SHARED-067 | rejects non-Indonesian or malformed locale id--ID | Assertion terpenuhi | PASS |
| SHARED-068 | prefers canonical Indonesia region while retaining exact engine tag | Assertion terpenuhi | PASS |
| SHARED-069 | advisory locale list empty tries explicit id-ID once | Assertion terpenuhi | PASS |
| SHARED-070 | advisory locale list incomplete tries explicit id-ID once | Assertion terpenuhi | PASS |
| SHARED-071 | locale enumeration failure still tries Indonesian without an English default | Assertion terpenuhi | PASS |
| SHARED-072 | web requests id-ID without enumeration | Assertion terpenuhi | PASS |
| SHARED-073 | initialization exception is not reported as unavailable language | Assertion terpenuhi | PASS |
| SHARED-074 | permission denied is distinct from initialization and language errors | Assertion terpenuhi | PASS |
| SHARED-075 | missing Android recognition service is identified after initialization false | Assertion terpenuhi | PASS |
| SHARED-076 | initialization false with microphone permission and available service remains an initialization error | Assertion terpenuhi | PASS |
| SHARED-077 | listen exception stops startup timer and reports microphone failure | Assertion terpenuhi | PASS |
| SHARED-078 | engine code error_permission has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-079 | engine code not-allowed has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-080 | engine code error_language_not_supported has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-081 | engine code error_language_unavailable has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-082 | engine code error_network has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-083 | engine code error_network_timeout has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-084 | engine code error_audio_error has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-085 | engine code error_speech_timeout has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-086 | engine code error_no_match has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-087 | engine code error_busy has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-088 | engine code error_server_disconnected has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-089 | engine code unknown-sensitive-payload has its own cause and does not retry a call | Assertion terpenuhi | PASS |
| SHARED-090 | retry after error creates one fresh Indonesian listening session | Assertion terpenuhi | PASS |
| SHARED-091 | language enumeration timeout is advisory and uses id-ID | Assertion terpenuhi | PASS |
| SHARED-092 | initialization timeout is bounded and never starts recognition | Assertion terpenuhi | PASS |
| SHARED-093 | no listening signal reaches a bounded startup timeout | Assertion terpenuhi | PASS |
| SHARED-094 | cancellation during locale loading prevents a late microphone start | Assertion terpenuhi | PASS |
| SHARED-095 | debug diagnostics exclude transcripts, contact names, numbers and untrusted locale labels | Assertion terpenuhi | PASS |
| SHARED-096 | permission recovery opens settings without starting another microphone session | Assertion terpenuhi | PASS |
| SHARED-097 | permission recovery handles unavailable settings without starting another microphone session | Assertion terpenuhi | PASS |
| SHARED-098 | default and disabled mode only open dialer | Assertion terpenuhi | PASS |
| SHARED-099 | enable requests permission in context and saves preference; restart reads it | Assertion terpenuhi | PASS |
| SHARED-100 | denied cannot enable direct calls and falls back to dialer | Assertion terpenuhi | PASS |
| SHARED-101 | permanentlyDenied cannot enable direct calls and falls back to dialer | Assertion terpenuhi | PASS |
| SHARED-102 | unsupported device uses dialer | Assertion terpenuhi | PASS |
| SHARED-103 | confirmed personal target dispatches ACTION_CALL adapter once without dialer | Assertion terpenuhi | PASS |
| SHARED-104 | a prompt made in dialer mode cannot be promoted after opt-in | Assertion terpenuhi | PASS |
| SHARED-105 | short/service/repeated number 112 cannot use direct call | Assertion terpenuhi | PASS |
| SHARED-106 | short/service/repeated number 119 cannot use direct call | Assertion terpenuhi | PASS |
| SHARED-107 | short/service/repeated number 117 cannot use direct call | Assertion terpenuhi | PASS |
| SHARED-108 | short/service/repeated number 911 cannot use direct call | Assertion terpenuhi | PASS |
| SHARED-109 | short/service/repeated number 1234567 cannot use direct call | Assertion terpenuhi | PASS |
| SHARED-110 | short/service/repeated number 00000000 cannot use direct call | Assertion terpenuhi | PASS |
| SHARED-111 | official long numbers and regional contacts cannot use direct calls | Assertion terpenuhi | PASS |
| SHARED-112 | invalid number rejects without any telephone action | Assertion terpenuhi | PASS |
| SHARED-113 | equivalent Indonesian and international forms of official numbers remain blocked | Assertion terpenuhi | PASS |
| SHARED-114 | revoked permission and disabled setting cannot execute a formerly direct prompt | Assertion terpenuhi | PASS |
| SHARED-115 | missing native adapter safely falls back | Assertion terpenuhi | PASS |
| SHARED-116 | settings toggle enables and disables with visible busy feedback | Assertion terpenuhi | PASS |
| SHARED-117 | known pre-dispatch failure safely opens dialer | Assertion terpenuhi | PASS |
| SHARED-118 | uncertain execution never retries or opens dialer | Assertion terpenuhi | PASS |
| SHARED-119 | unexpected execution never retries or opens dialer | Assertion terpenuhi | PASS |
| SHARED-120 | unclassified native exception is uncertain without retry | Assertion terpenuhi | PASS |
| SHARED-121 | late native response times out without automatic fallback | Assertion terpenuhi | PASS |
| SHARED-122 | web stays on tel adapter without Android method calls | Assertion terpenuhi | PASS |
| SHARED-123 | iOS stays on tel adapter without Android method calls | Assertion terpenuhi | PASS |
| SHARED-124 | settings fit narrow enlarged text and show permission denial | Assertion terpenuhi | PASS |
| SHARED-125 | keyboard can toggle and refresh settings; unsupported hardware can still turn mode off | Assertion terpenuhi | PASS |
| SHARED-126 | contact needs confirmation and cancellation never opens phone | Assertion terpenuhi | PASS |
| SHARED-127 | unverified contact cannot open a dialer | Assertion terpenuhi | PASS |
| SHARED-128 | outside polygons does not claim absolute safety | Assertion terpenuhi | PASS |
| SHARED-129 | Level I inside KRB reports normal activity but preserves KRB caution | Assertion terpenuhi | PASS |
| SHARED-130 | raised level inside matching KRB shows official recommendation | Assertion terpenuhi | PASS |
| SHARED-131 | missing status, unverified coverage and poor GPS are unknown | Assertion terpenuhi | PASS |
| SHARED-132 | marker colors map activity levels and keep unknown distinct | Assertion terpenuhi | PASS |
| SHARED-133 | old activity report cannot be used to announce a current level | Assertion terpenuhi | PASS |
| SHARED-134 | map card hides volcano recommendation outside known KRB | Assertion terpenuhi | PASS |
| SHARED-135 | Padang prioritizes West Sumatra and excludes other islands | Assertion terpenuhi | PASS |
| SHARED-136 | every phase presents actions, reasons, avoidances and a summary | Assertion terpenuhi | PASS |
| SHARED-137 | sources show the selected action reference and open the exact official link | Assertion terpenuhi | PASS |
| SHARED-138 | reduced motion stays static and step back restores the previous action | Assertion terpenuhi | PASS |
| SHARED-139 | illustration keeps looping until paused and resumes on request | Assertion terpenuhi | PASS |
| SHARED-140 | guide fits phones with enlarged text and desktop widths | Assertion terpenuhi | PASS |
| SHARED-141 | range includes the whole last calendar day and uses the event date | Assertion terpenuhi | PASS |
| SHARED-142 | BNPB bulletin date-only events overlap both ends and never invent an event time | Assertion terpenuhi | PASS |
| SHARED-143 | matches administrative components and common province spellings | Assertion terpenuhi | PASS |
| SHARED-144 | users can select an unlisted city even with an empty feed | Assertion terpenuhi | PASS |
| SHARED-145 | official raster references match 40 exact volcano names and source URLs | Assertion terpenuhi | PASS |
| SHARED-146 | official map action appears only for a verified document | Assertion terpenuhi | PASS |
| SHARED-147 | iOS requests a tel handler and reports availability: true | Assertion terpenuhi | PASS |
| SHARED-148 | iOS requests a tel handler and reports availability: false | Assertion terpenuhi | PASS |
| SHARED-149 | normalization preserves destination: 117 | Assertion terpenuhi | PASS |
| SHARED-150 | normalization preserves destination: 112 | Assertion terpenuhi | PASS |
| SHARED-151 | normalization preserves destination: 0751778775 | Assertion terpenuhi | PASS |
| SHARED-152 | normalization preserves destination: 0812 3456-7890 | Assertion terpenuhi | PASS |
| SHARED-153 | normalization preserves destination: +62 (812) 3456-7890 | Assertion terpenuhi | PASS |
| SHARED-154 | normalization preserves destination: +1 (202) 555-0123 | Assertion terpenuhi | PASS |
| SHARED-155 | rejects malformed or executable dial target:  | Assertion terpenuhi | PASS |
| SHARED-156 | rejects malformed or executable dial target: 12 | Assertion terpenuhi | PASS |
| SHARED-157 | rejects malformed or executable dial target: +00123456789 | Assertion terpenuhi | PASS |
| SHARED-158 | rejects malformed or executable dial target: 1234567890123456 | Assertion terpenuhi | PASS |
| SHARED-159 | rejects malformed or executable dial target: 117;123 | Assertion terpenuhi | PASS |
| SHARED-160 | rejects malformed or executable dial target: 117# | Assertion terpenuhi | PASS |
| SHARED-161 | rejects malformed or executable dial target: *123# | Assertion terpenuhi | PASS |
| SHARED-162 | rejects malformed or executable dial target: tel:117 | Assertion terpenuhi | PASS |
| SHARED-163 | rejects malformed or executable dial target: abc117 | Assertion terpenuhi | PASS |
| SHARED-164 | rejects malformed or executable dial target: ++62812345678 | Assertion terpenuhi | PASS |
| SHARED-165 | dialer channel receives normalized long number without placing a call | Assertion terpenuhi | PASS |
| SHARED-166 | field help has an accessible name and opens on tap | Assertion terpenuhi | PASS |
| SHARED-167 | existing IconButton tooltips also respond to keyboard focus | Assertion terpenuhi | PASS |
| SHARED-168 | hover shows tooltip without intercepting the action | Assertion terpenuhi | PASS |
| SHARED-169 | keyboard focus shows tooltip and Escape dismisses it | Assertion terpenuhi | PASS |
| SHARED-170 | long press shows tooltip on a narrow touch screen | Assertion terpenuhi | PASS |
| SHARED-171 | period dates are localized once and numbered recommendations keep decimal distances intact | Assertion terpenuhi | PASS |
| SHARED-172 | stored guide keeps identity, source and recommendation and restores as a copy | Assertion terpenuhi | PASS |
| SHARED-173 | corrupt stored data is ignored and invalid locations are rejected | Assertion terpenuhi | PASS |
| SHARED-174 | GPS denial leaves manual selection usable and does not fetch a report | Assertion terpenuhi | PASS |
| SHARED-175 | guide is read aloud, saved and restored without network on a phone | Assertion terpenuhi | PASS |
| SHARED-176 | report identity mismatch is rejected and another volcano copy is not reused | Assertion terpenuhi | PASS |
| SHARED-177 | alias lookup announces target then voice confirmation dispatches once | Assertion terpenuhi | PASS |
| SHARED-178 | voice cancellation removes pending call and invalidates confirmation callbacks | Assertion terpenuhi | PASS |
| SHARED-179 | confirmation expires and cannot be reused | Assertion terpenuhi | PASS |
| SHARED-180 | closing the panel cancels pending target and ignores old callbacks | Assertion terpenuhi | PASS |
| SHARED-181 | same names require explicit target choice before confirmation | Assertion terpenuhi | PASS |
| SHARED-182 | missing contact and standalone confirmation cannot open dialer | Assertion terpenuhi | PASS |
| SHARED-183 | contact edits invalidate an already displayed confirmation | Assertion terpenuhi | PASS |
| SHARED-184 | find contact lists results without preparing a call | Assertion terpenuhi | PASS |
| SHARED-185 | back exits existing panel and asks app to go back | Assertion terpenuhi | PASS |
| SHARED-186 | permission denial is recoverable without a phone action | Assertion terpenuhi | PASS |
| SHARED-187 | manual confirmation remains available if confirmation STT fails | Assertion terpenuhi | PASS |
| SHARED-188 | low confidence requires repetition or manual selection | Assertion terpenuhi | PASS |
| SHARED-189 | timed out TTS is stopped before listening for confirmation | Assertion terpenuhi | PASS |
| SHARED-190 | manual confirmation stops active STT and cannot dispatch twice | Assertion terpenuhi | PASS |
| SHARED-191 | dialer error displays the exact target and copy fallback | Assertion terpenuhi | PASS |
| SHARED-192 | cancel and stop futures have finite waiting time | Assertion terpenuhi | PASS |
| SHARED-193 | direct confirmation by voice submits once and ignores stale callback | Assertion terpenuhi | PASS |
| SHARED-194 | direct confirmation by button submits once and ignores stale callback | Assertion terpenuhi | PASS |
| SHARED-195 | direct mode rejects batal and stale confirmation | Assertion terpenuhi | PASS |
| SHARED-196 | direct mode rejects jangan telepon ibu and stale confirmation | Assertion terpenuhi | PASS |
| SHARED-197 | direct mode rejects expired and stale confirmation | Assertion terpenuhi | PASS |
| SHARED-198 | direct mode rejects closed and stale confirmation | Assertion terpenuhi | PASS |
| SHARED-199 | direct mode rejects changed and stale confirmation | Assertion terpenuhi | PASS |
| SHARED-200 | direct mode rejects ambiguous and stale confirmation | Assertion terpenuhi | PASS |
| SHARED-201 | direct mode rejects session ended and stale confirmation | Assertion terpenuhi | PASS |
| SHARED-202 | direct confirmation aborts when microphone cannot stop | Assertion terpenuhi | PASS |
| SHARED-203 | confirmation remains reachable at 320px with 200 percent text | Assertion terpenuhi | PASS |
| SHARED-204 | navigation: buka beranda | Assertion terpenuhi | PASS |
| SHARED-205 | navigation: tolong buka panduan | Assertion terpenuhi | PASS |
| SHARED-206 | navigation: bisa tampilkan peta sekarang | Assertion terpenuhi | PASS |
| SHARED-207 | navigation: aktivitas gunung | Assertion terpenuhi | PASS |
| SHARED-208 | navigation: status gunung api | Assertion terpenuhi | PASS |
| SHARED-209 | navigation: buka berita | Assertion terpenuhi | PASS |
| SHARED-210 | navigation: berita gunung api | Assertion terpenuhi | PASS |
| SHARED-211 | navigation: notifikasi | Assertion terpenuhi | PASS |
| SHARED-212 | navigation: buka menu | Assertion terpenuhi | PASS |
| SHARED-213 | navigation: bukan peta, buka berita | Assertion terpenuhi | PASS |
| SHARED-214 | navigation: tidak perlu berita, buka peta | Assertion terpenuhi | PASS |
| SHARED-215 | navigation: bukan peta buka berita | Assertion terpenuhi | PASS |
| SHARED-216 | navigation: jangan telepon ibu, buka beranda | Assertion terpenuhi | PASS |
| SHARED-217 | navigation: kembali ke home | Assertion terpenuhi | PASS |
| SHARED-218 | cancel: batalkan peta | Assertion terpenuhi | PASS |
| SHARED-219 | cancel: batal | Assertion terpenuhi | PASS |
| SHARED-220 | cancel: jangan telepon ibu | Assertion terpenuhi | PASS |
| SHARED-221 | cancel: tidak | Assertion terpenuhi | PASS |
| SHARED-222 | cancel: bukan mama | Assertion terpenuhi | PASS |
| SHARED-223 | confirmation: ya telepon | Assertion terpenuhi | PASS |
| SHARED-224 | confirmation: iya | Assertion terpenuhi | PASS |
| SHARED-225 | confirmation: ya, telepon | Assertion terpenuhi | PASS |
| SHARED-226 | confirmation: konfirmasi | Assertion terpenuhi | PASS |
| SHARED-227 | confirmation: lanjutkan panggilan | Assertion terpenuhi | PASS |
| SHARED-228 | contact names and aliases become a query, never an immediate call | Assertion terpenuhi | PASS |
| SHARED-229 | back, ambiguity and unknown remain distinct | Assertion terpenuhi | PASS |
| SHARED-230 | specific feature names are unique but shared keywords yield several results | Assertion terpenuhi | PASS |
| SHARED-231 | long sentences collect whole keywords without duplicate destinations | Assertion terpenuhi | PASS |
| SHARED-232 | initial panel has no quick menu and never requests mic on its own | Assertion terpenuhi | PASS |
| SHARED-233 | only a unique final utterance opens the feature | Assertion terpenuhi | PASS |
| SHARED-234 | gunung offers relevant choices after final speech, never auto opens | Assertion terpenuhi | PASS |
| SHARED-235 | permission denial and unknown speech do not reveal a fallback menu | Assertion terpenuhi | PASS |
| SHARED-236 | retry clears old choices and close ignores late speech | Assertion terpenuhi | PASS |
| SHARED-237 | voice results fit a narrow screen with large text | Assertion terpenuhi | PASS |
| SHARED-238 | all six bundled atlases decode with the expected grid dimensions | Assertion terpenuhi | PASS |
| SHARED-239 | MAGMA references preserve distinct volcano identities and valid coordinates | Assertion terpenuhi | PASS |
| SHARED-240 | illustrations have no overlay and unknown names keep the map fallback | Assertion terpenuhi | PASS |
| SHARED-241 | matches verified village, city and province without guessing | Assertion terpenuhi | PASS |
| WEB-001 | reverse lookup reads province and caches the coordinate result | Assertion terpenuhi | PASS |
| WEB-002 | filters by normalized exact province and sorts verified distances | Assertion terpenuhi | PASS |
| WEB-003 | unknown region yields no province match | Assertion terpenuhi | PASS |
| WEB-004 | reverse lookup rejects HTTP and malformed responses | Assertion terpenuhi | PASS |
| WEB-005 | does not infer district from a city_district-only label | Assertion terpenuhi | PASS |
| WEB-006 | requires consent and sends once before confirming success | Assertion terpenuhi | PASS |
| WEB-007 | keeps user entries and shows server validation after failure | Assertion terpenuhi | PASS |
| WEB-008 | web uncertain retry reuses key until receipt is confirmed | Assertion terpenuhi | PASS |
| WEB-009 | posts contract fields and image bytes as multipart | Assertion terpenuhi | PASS |
| WEB-010 | sends complaint without files and reports validation fields | Assertion terpenuhi | PASS |
| WEB-011 | maps rate limit and does not treat server errors as success | Assertion terpenuhi | PASS |
| WEB-012 | timeout warns that persistence status is unknown | Assertion terpenuhi | PASS |
| WEB-013 | renders OSM references without changing the user location | Assertion terpenuhi | PASS |
| WEB-014 | handles narrow, tablet, and desktop widths without overflow | Assertion terpenuhi | PASS |
| WEB-015 | shows a retry state when the Laravel data request fails | Assertion terpenuhi | PASS |
| WEB-016 | activity list opens API detail and preserves source timestamps | Assertion terpenuhi | PASS |
| WEB-017 | maps nullable activity metadata and level without inventing values | Assertion terpenuhi | PASS |
| WEB-018 | detail orders reports by source publication time, not retrieval time | Assertion terpenuhi | PASS |
| WEB-019 | rejects reports associated with a different volcano | Assertion terpenuhi | PASS |
| WEB-020 | repository maps an empty list and requests normal Laravel endpoint | Assertion terpenuhi | PASS |
| WEB-021 | repository preserves API 404 for a missing volcano detail | Assertion terpenuhi | PASS |
| WEB-022 | posts exact coordinates and parses every returned KRB feature | Assertion terpenuhi | PASS |
| WEB-023 | rejects non-success HTTP response without pretending there is no hazard | Assertion terpenuhi | PASS |
| WEB-024 | Siaga location is explicit and does not request legacy routing | Assertion terpenuhi | PASS |
| WEB-025 | Siaga service failure stays unknown and refresh can recover | Assertion terpenuhi | PASS |
| WEB-026 | Siaga preview uses the matching API report and exposes its recommendation | Assertion terpenuhi | PASS |
| WEB-027 | tapping a mountain fetches API identity when no regional list has loaded | Assertion terpenuhi | PASS |
| WEB-028 | overview marker uses its reported activity level color | Assertion terpenuhi | PASS |
| WEB-029 | overview icons resolve exact API IDs and aliases without guessing | Assertion terpenuhi | PASS |
| WEB-030 | initial map shows all volcano locations without KRB or location permission | Assertion terpenuhi | PASS |
| WEB-031 | map keeps the device pin and volcano icons without generic evacuation points | Assertion terpenuhi | PASS |
| WEB-032 | route is requested only after explicit selection and leaves location unchanged | Tidak terverifikasi | SKIP |
| WEB-033 | location plus route consent calculates one nearby Point automatically | Tidak terverifikasi | SKIP |
| WEB-034 | route coordinate sharing can be cancelled without a request | Tidak terverifikasi | SKIP |
| WEB-035 | polygon reference has no route action and sends no request | Tidak terverifikasi | SKIP |
| WEB-036 | opens limited OSM references from the map page | Tidak terverifikasi | SKIP |
| WEB-037 | requests geolocation only on tap and shows the actual fix | Tidak terverifikasi | SKIP |
| WEB-038 | map button requests location without an extra choice | Assertion terpenuhi | PASS |
| WEB-039 | refresh uses the latest device fix and recenters the map | Assertion terpenuhi | PASS |
| WEB-040 | late area lookup cannot overwrite area for a refreshed location | Assertion terpenuhi | PASS |
| WEB-041 | partial address omits every unavailable address row | Assertion terpenuhi | PASS |
| WEB-042 | address retry does not request device location again | Assertion terpenuhi | PASS |
| WEB-043 | stalled address lookup reaches an error state | Assertion terpenuhi | PASS |
| WEB-044 | stalled hazard analysis reaches an error state | Assertion terpenuhi | PASS |
| WEB-045 | OSM references load after location and can be retried | Tidak terverifikasi | SKIP |
| WEB-046 | refresh keeps the selected location visible on the map | Assertion terpenuhi | PASS |
| WEB-047 | permission denied keeps initial map visible and explains why | Assertion terpenuhi | PASS |
| WEB-048 | rejects invalid coordinates and handles timeout | Assertion terpenuhi | PASS |
| WEB-049 | map and details fit phone, tablet, and desktop widths | Assertion terpenuhi | PASS |
| WEB-050 | province scoped volcano card opens selected API record | Assertion terpenuhi | PASS |
| WEB-051 | reverse geocoding runs automatically after location is found | Assertion terpenuhi | PASS |
| WEB-052 | hazard analysis is explicit and displays BIG matches and limits | Tidak terverifikasi | SKIP |
| WEB-053 | location refresh requests fresh data without moving map camera | Assertion terpenuhi | PASS |
| WEB-054 | request failure remains neutral and can be retried | Tidak terverifikasi | SKIP |
| WEB-055 | location card remains readable at larger text scale | Assertion terpenuhi | PASS |
| WEB-056 | analysis response for an old location is discarded | Assertion terpenuhi | PASS |
| WEB-057 | map lookups run once and survive navigation away and back | Assertion terpenuhi | PASS |
| WEB-058 | map volcano opens matching Laravel report and retains location on return | Assertion terpenuhi | PASS |
| WEB-059 | shell loads API news once and keeps detail/back navigation | Assertion terpenuhi | PASS |
| WEB-060 | existing category, date and search filters use API stories | Assertion terpenuhi | PASS |
| WEB-061 | region filter combines with category, resets, and shows empty state | Assertion terpenuhi | PASS |
| WEB-062 | carousel safely displays one item and empty feed | Assertion terpenuhi | PASS |
| WEB-063 | empty, loading and error states never substitute demo news | Assertion terpenuhi | PASS |
| WEB-064 | news layout fits phone and desktop widths | Assertion terpenuhi | PASS |
| WEB-065 | maps Laravel news to HomeStory and removes duplicate IDs | Assertion terpenuhi | PASS |
| WEB-066 | accepts successful empty response | Assertion terpenuhi | PASS |
| WEB-067 | reports HTTP errors and does not silently use sample stories | Assertion terpenuhi | PASS |
| WEB-068 | reports network and timeout failures | Assertion terpenuhi | PASS |
| WEB-069 | rejects malformed records and unsafe source/image URLs | Assertion terpenuhi | PASS |
| WEB-070 | back button sits below the notification title on small and wide layouts | Assertion terpenuhi | PASS |
| WEB-071 | shows loading then live API fields and source sync time | Assertion terpenuhi | PASS |
| WEB-072 | shows an explicit empty state for an empty successful feed | Assertion terpenuhi | PASS |
| WEB-073 | shows API error and retries without sample data | Assertion terpenuhi | PASS |
| WEB-074 | category chips request the matching server-side feed | Assertion terpenuhi | PASS |
| WEB-075 | weather uses the current verified area without a dropdown | Assertion terpenuhi | PASS |
| WEB-076 | parses notification metadata and requests the selected page | Assertion terpenuhi | PASS |
| WEB-077 | sends the selected notification category to the API | Assertion terpenuhi | PASS |
| WEB-078 | loads the selected ADM4 forecast from the Laravel cache endpoint | Assertion terpenuhi | PASS |
| WEB-079 | accepts a successful empty response as an empty feed | Assertion terpenuhi | PASS |
| WEB-080 | reports HTTP errors without substituting sample notifications | Assertion terpenuhi | PASS |
| WEB-081 | rejects malformed JSON | Assertion terpenuhi | PASS |
| WEB-082 | bell badge follows the earthquake count and hides at zero | Assertion terpenuhi | PASS |
| WEB-083 | loads Point and Polygon with GeoJSON longitude latitude ordering | Assertion terpenuhi | PASS |
| WEB-084 | rejects OSM data represented as verified or linked to a disaster type | Assertion terpenuhi | PASS |
| WEB-085 | rejects coordinates outside valid longitude and latitude ranges | Assertion terpenuhi | PASS |
| WEB-086 | a collapsed browser surface preserves the last usable layout | Assertion terpenuhi | PASS |
| WEB-087 | collapsed startup uses the display until viewport metrics arrive | Assertion terpenuhi | PASS |
| WEB-088 | startup waits when both viewport and display are collapsed | Assertion terpenuhi | PASS |
| WEB-089 | normal viewport Size(1440.0, 900.0) keeps its actual layout size | Assertion terpenuhi | PASS |
| WEB-090 | normal viewport Size(1366.0, 768.0) keeps its actual layout size | Assertion terpenuhi | PASS |
| WEB-091 | normal viewport Size(1280.0, 720.0) keeps its actual layout size | Assertion terpenuhi | PASS |
| WEB-092 | normal viewport Size(1024.0, 768.0) keeps its actual layout size | Assertion terpenuhi | PASS |
| WEB-093 | normal viewport Size(768.0, 1024.0) keeps its actual layout size | Assertion terpenuhi | PASS |
| WEB-094 | posts origin and selected OSM ID and parses GeoJSON lon lat order | Assertion terpenuhi | PASS |
| WEB-095 | rejects malformed geometry or an altered warning contract | Assertion terpenuhi | PASS |
| WEB-096 | rejects an out-of-range coordinate and invalid source URL | Assertion terpenuhi | PASS |
| WEB-097 | surfaces backend unavailable error without inventing a route | Assertion terpenuhi | PASS |
| WEB-098 | parses official BIG metadata and Polygon/MultiPolygon features | Assertion terpenuhi | PASS |
| WEB-099 | matches features by database ID and exact normalized volcano name | Assertion terpenuhi | PASS |
| WEB-100 | preserves polygon holes and GeoJSON longitude/latitude order | Assertion terpenuhi | PASS |
| WEB-101 | rejects malformed data and simulation data | Assertion terpenuhi | PASS |
| WEB-102 | a feature with unverified provenance is excluded from rendering | Assertion terpenuhi | PASS |
| WEB-103 | invalid individual geometry is skipped and counted | Assertion terpenuhi | PASS |
| WEB-104 | text size control stays below the voice modal and returns on close | Assertion terpenuhi | PASS |
| WEB-105 | feedback follows preparation, partial speech and actual opening | Assertion terpenuhi | PASS |
| WEB-106 | errors and unrecognized results stop feedback and allow retry | Assertion terpenuhi | PASS |
| WEB-107 | ambiguous results show choices instead of continuing progress | Assertion terpenuhi | PASS |
| WEB-108 | stop ignores late speech and removes the activity indicator | Assertion terpenuhi | PASS |
| WEB-109 | session completion clears feedback without claiming a destination | Assertion terpenuhi | PASS |
| WEB-110 | hint saves dismissal and opens voice only on request: false | Assertion terpenuhi | PASS |
| WEB-111 | hint saves dismissal and opens voice only on request: true | Assertion terpenuhi | PASS |
| WEB-112 | waves animate during capture and stop when processing starts | Assertion terpenuhi | PASS |
| WEB-113 | success and failure use different colors and result symbols | Assertion terpenuhi | PASS |
| WEB-114 | reduced motion stops waves while retaining listening status | Assertion terpenuhi | PASS |
| WEB-115 | location is requested only after using the map button | Assertion terpenuhi | PASS |
| WEB-116 | web speech results select the existing mitigation page | Assertion terpenuhi | PASS |
| WEB-117 | list handles small, tablet, and desktop widths and opens selected ID | Assertion terpenuhi | PASS |
| WEB-118 | Bromo marker is the official MAGMA point inside its KRB III | Assertion terpenuhi | PASS |
| WEB-119 | shows only the selected gunung marker and matched BIG KRB | Assertion terpenuhi | PASS |
| WEB-120 | does not draw an unverified marker or unmatched KRB | Assertion terpenuhi | PASS |
| WEB-121 | can hide KRB polygons without hiding the verified marker | Assertion terpenuhi | PASS |
| WEB-122 | map remains responsive and supports pan and pinch zoom | Assertion terpenuhi | PASS |
| WEB-123 | desktop mouse drag pans and wheel zooms inside the map | Assertion terpenuhi | PASS |
| WEB-124 | map footer and controls fit supported web widths | Assertion terpenuhi | PASS |
| WEB-125 | an unreadable KRB asset keeps a verified location usable | Assertion terpenuhi | PASS |
| WEB-126 | report panel collapses and expands while retaining the report | Assertion terpenuhi | PASS |
| WEB-127 | the intro reveals the name before the tagline and keeps the landscape moving at width 390.0 | Assertion terpenuhi | PASS |
| WEB-128 | the intro reveals the name before the tagline and keeps the landscape moving at width 1280.0 | Assertion terpenuhi | PASS |
| WEB-129 | Lewati works during the entrance and completes once | Assertion terpenuhi | PASS |
| WEB-130 | reduced motion goes straight to the app even when enabled mid-intro | Assertion terpenuhi | PASS |
| WEB-131 | shared text colors meet the 4.5:1 AA ratio on their tested surfaces | Assertion terpenuhi | PASS |
| WEB-132 | font size setting scales text and navigation has 48dp targets | Assertion terpenuhi | PASS |
| WEB-133 | header navigation fits supported and collapsed widths | Assertion terpenuhi | PASS |
| WEB-134 | admin login validates required fields and never grants access | Assertion terpenuhi | PASS |
| WEB-135 | admin preview navigation and server-unavailable state fit layouts | Assertion terpenuhi | PASS |
| WEB-136 | activity page does not substitute local examples when API is unavailable | Assertion terpenuhi | PASS |
| WEB-137 | news does not substitute local examples when API is unavailable | Assertion terpenuhi | PASS |
| WEB-138 | news error state fits a desktop viewport | Assertion terpenuhi | PASS |
| WEB-139 | notifications require the Laravel feed and offer retry | Assertion terpenuhi | PASS |
| WEB-140 | live notifications error state fits a desktop viewport | Assertion terpenuhi | PASS |
| WEB-141 | live notifications do not expose sample destinations | Assertion terpenuhi | PASS |
| WEB-142 | emergency contacts open from Menu and call choices are safe | Assertion terpenuhi | PASS |
| WEB-143 | emergency contacts fit a desktop viewport | Assertion terpenuhi | PASS |
| WEB-144 | complaint tab validates fields and requires consent before submitting | Assertion terpenuhi | PASS |
| WEB-145 | all guide stages open from the menu and return at width 390.0 | Assertion terpenuhi | PASS |
| WEB-146 | all guide stages open from the menu and return at width 1280.0 | Assertion terpenuhi | PASS |
| MOBILE-001 | mobile upload sends in-memory photo bytes and checks confirmed receipt | Assertion terpenuhi | PASS |
| MOBILE-002 | mobile 422 exposes field errors without losing their names | Assertion terpenuhi | PASS |
| MOBILE-003 | mobile status 200 never reports success | Assertion terpenuhi | PASS |
| MOBILE-004 | mobile status 429 never reports success | Assertion terpenuhi | PASS |
| MOBILE-005 | mobile status 500 never reports success | Assertion terpenuhi | PASS |
| MOBILE-006 | mobile invalid receipt never reports success | Assertion terpenuhi | PASS |
| MOBILE-007 | mobile uncertain retry keeps the same submission key | Assertion terpenuhi | PASS |
| MOBILE-008 | bundled contacts have unique ids and source metadata | Assertion terpenuhi | PASS |
| MOBILE-009 | unverified contact attribution does not claim official verification | Assertion terpenuhi | PASS |
| MOBILE-010 | offline emergency contacts show sources and keep dial confirmation | Assertion terpenuhi | PASS |
| MOBILE-011 | failed server submission keeps form data and shows no success | Assertion terpenuhi | PASS |
| MOBILE-012 | successful list sync is saved locally and can be read offline | Assertion terpenuhi | PASS |
| MOBILE-013 | repeated sync updates rows without duplicating server IDs | Assertion terpenuhi | PASS |
| MOBILE-014 | failed network refresh preserves previously stored cache | Assertion terpenuhi | PASS |
| MOBILE-015 | empty list response keeps an existing cache | Assertion terpenuhi | PASS |
| MOBILE-016 | a volcano missing from the latest source list is retained as cached detail, not marked inactive | Assertion terpenuhi | PASS |
| MOBILE-017 | detail and related reports can be read from cache offline | Assertion terpenuhi | PASS |
| MOBILE-018 | detail without reports and nullable values remain valid | Assertion terpenuhi | PASS |
| MOBILE-019 | activity page displays cached data and keeps unknown status unverified | Assertion terpenuhi | PASS |
| MOBILE-020 | detail page displays cached reports when API is offline | Assertion terpenuhi | PASS |
| MOBILE-021 | empty local database and failed API offers retry | Assertion terpenuhi | PASS |
| MOBILE-022 | cached detail without reports and nullable fields is clear | Assertion terpenuhi | PASS |
| MOBILE-023 | online indicator follows the independent connectivity probe | Assertion terpenuhi | PASS |
| MOBILE-024 | Home and primary tab pages render inside the shell | Assertion terpenuhi | PASS |
| MOBILE-025 | Unavailable API does not show local example stories as news | Assertion terpenuhi | PASS |
| MOBILE-026 | News tab shows an empty server error without local examples | Assertion terpenuhi | PASS |
| MOBILE-027 | existing menu opens the illustrated guide and returns | Assertion terpenuhi | PASS |
| MOBILE-028 | Siaga mobile service failure keeps location and reports unknown | Assertion terpenuhi | PASS |
| MOBILE-029 | Siaga mobile timeout keeps location and reports unknown | Assertion terpenuhi | PASS |
| MOBILE-030 | mobile hazard parser keeps KRB identities for the Siaga assessment | Assertion terpenuhi | PASS |
| MOBILE-031 | Siaga preview resolves the selected server ID and displays the recommendation | Assertion terpenuhi | PASS |
| MOBILE-032 | overview tap opens the matching server record with no device location | Assertion terpenuhi | PASS |
| MOBILE-033 | initial map shows 69 small volcano icons without KRB or permission | Assertion terpenuhi | PASS |
| MOBILE-034 | GeoJSON Point and Polygon coordinates use longitude, latitude order | Assertion terpenuhi | PASS |
| MOBILE-035 | invalid OSM coordinates are rejected | Assertion terpenuhi | PASS |
| MOBILE-036 | approved location plus route calculates one Laravel route | Tidak terverifikasi | SKIP |
| MOBILE-037 | does not show example stories while the server request is pending | Assertion terpenuhi | PASS |
| MOBILE-038 | successful empty server response is shown as empty, not examples | Assertion terpenuhi | PASS |
| MOBILE-039 | server article appears with its source in detail | Assertion terpenuhi | PASS |
| MOBILE-040 | BMKG detail shows event times, region and source inside the app | Assertion terpenuhi | PASS |
| MOBILE-041 | news update notice floats and disappears after five seconds | Assertion terpenuhi | PASS |
| MOBILE-042 | old media index cache is not shown after returning to BNPB | Assertion terpenuhi | PASS |
| MOBILE-043 | old MAGMA cache is not presented as media news | Assertion terpenuhi | PASS |
| MOBILE-044 | server news persists when repository and database are reopened | Assertion terpenuhi | PASS |
| MOBILE-045 | failed synchronization preserves the last valid cache | Assertion terpenuhi | PASS |
| MOBILE-046 | successful empty response replaces cache and remains distinguishable | Assertion terpenuhi | PASS |
| MOBILE-047 | no-cache failure stays empty and server data is cached | Assertion terpenuhi | PASS |
| MOBILE-048 | database upgrade preserves existing volcano cache tables | Assertion terpenuhi | PASS |
| MOBILE-049 | valid absolute image URLs map; missing and malformed values fall back | Assertion terpenuhi | PASS |
| MOBILE-050 | news search, category filter, detail and back work | Assertion terpenuhi | PASS |
| MOBILE-051 | category, region and date filters combine against news data | Assertion terpenuhi | PASS |
| MOBILE-052 | parses published news fields and source | Assertion terpenuhi | PASS |
| MOBILE-053 | unchanged server data does not report another update | Assertion terpenuhi | PASS |
| MOBILE-054 | parses imported archive rows from the normal published feed | Assertion terpenuhi | PASS |
| MOBILE-055 | parses BMKG alert metadata and keeps source URL HTTPS-only | Assertion terpenuhi | PASS |
| MOBILE-056 | generic article without BMKG metadata remains a normal article | Assertion terpenuhi | PASS |
| MOBILE-057 | invalid or non-HTTPS source URLs are omitted | Assertion terpenuhi | PASS |
| MOBILE-058 | successful empty response stays empty instead of using examples | Assertion terpenuhi | PASS |
| MOBILE-059 | expired and unbounded warnings are not displayed or cached | Assertion terpenuhi | PASS |
| MOBILE-060 | network failure without cache returns no fabricated news | Assertion terpenuhi | PASS |
| MOBILE-061 | malformed item does not fall back to fabricated content | Assertion terpenuhi | PASS |
| MOBILE-062 | shows API notification provenance and separates timestamps | Assertion terpenuhi | PASS |
| MOBILE-063 | valid empty API response shows an empty state | Assertion terpenuhi | PASS |
| MOBILE-064 | weather forecast opens the current verified area automatically | Assertion terpenuhi | PASS |
| MOBILE-065 | drops notifications without the verified Sumbar API scope | Assertion terpenuhi | PASS |
| MOBILE-066 | network failure displays cached data with a stale marker | Assertion terpenuhi | PASS |
| MOBILE-067 | network failure without cache shows retry and no sample data | Assertion terpenuhi | PASS |
| MOBILE-068 | legacy and expired cache entries are not current notifications | Assertion terpenuhi | PASS |
| MOBILE-069 | bell badge reflects earthquake count | Assertion terpenuhi | PASS |
| MOBILE-070 | tab switches overlap, retain input, and settle after an interruption | Assertion terpenuhi | PASS |
| MOBILE-071 | reduced motion changes tabs in the next frame | Assertion terpenuhi | PASS |
| MOBILE-072 | home contact confirmation and spoken gunung results open mitigation | Assertion terpenuhi | PASS |
| MOBILE-073 | mobile activity displays decoded local illustrations, not only Image widgets | Assertion terpenuhi | PASS |
| MOBILE-074 | Bromo marker uses the MAGMA crater reference instead of the displaced database point | Assertion terpenuhi | PASS |
| MOBILE-075 | known MAGMA references fill missing unverified database coordinates | Assertion terpenuhi | PASS |
| MOBILE-076 | only verified in-range coordinates become markers | Assertion terpenuhi | PASS |
| MOBILE-077 | MAGMA levels and unknown status map to separate marker colors | Assertion terpenuhi | PASS |
| MOBILE-078 | simulation GeoJSON uses longitude then latitude and zones | Assertion terpenuhi | PASS |
| MOBILE-079 | official BIG GeoJSON contains only verified and valid zones | Assertion terpenuhi | PASS |
| MOBILE-080 | simulation parser rejects malformed or untrusted GeoJSON | Assertion terpenuhi | PASS |
| MOBILE-081 | official parser rejects simulation-only and malformed data | Assertion terpenuhi | PASS |
| MOBILE-082 | map lists markers, legend, and selected marker information | Assertion terpenuhi | PASS |
| MOBILE-083 | simulation overlay keeps explicit warning when no official data | Assertion terpenuhi | PASS |
| E2E-001 | desktop: QA-P01 browser profiles isolate contacts; same profile persists without API or console leakage | Assertion terpenuhi | PASS |
| E2E-002 | desktop: QA-P02 existing Menu confirms bulk deletion and retains official contacts | Assertion terpenuhi | PASS |
| E2E-003 | mobile: QA-P01 browser profiles isolate contacts; same profile persists without API or console leakage | Assertion terpenuhi | PASS |
| E2E-004 | mobile: QA-P02 existing Menu confirms bulk deletion and retains official contacts | Assertion terpenuhi | PASS |
| E2E-005 | desktop: QA-E10 peta tetap dapat digunakan ketika tile dan layanan analisis gagal | Assertion terpenuhi | PASS |
| E2E-006 | desktop: QA-E01 navigasi berita dan tooltip ukuran teks | Assertion terpenuhi | PASS |
| E2E-007 | desktop: QA-E02 validasi kosong dan format telepon mencegah request | Assertion terpenuhi | PASS |
| E2E-008 | desktop: QA-E03 persetujuan dan pengiriman ke Laravel menghasilkan referensi | Assertion terpenuhi | PASS |
| E2E-009 | desktop: QA-E04 server menolak isian, nilai tetap tersimpan dan error dekat kolom | Assertion terpenuhi | PASS |
| E2E-010 | desktop: QA-E05 double submission hanya mengirim satu request | Assertion terpenuhi | PASS |
| E2E-011 | desktop: QA-E06 admin tetap pratinjau tanpa memberikan akses | Assertion terpenuhi | PASS |
| E2E-012 | desktop: QA-E07 berita dapat dicari dan detail berasal dari respons API | Assertion terpenuhi | PASS |
| E2E-013 | desktop: QA-E08 peta menangani izin lokasi ditolak dan navigasi aktivitas gunung | Assertion terpenuhi | PASS |
| E2E-014 | desktop: QA-E09 panduan mitigasi dan konfirmasi kontak tetap dapat dibuka | Assertion terpenuhi | PASS |
| E2E-015 | mobile: QA-E10 peta tetap dapat digunakan ketika tile dan layanan analisis gagal | Assertion terpenuhi | PASS |
| E2E-016 | mobile: QA-E01 navigasi berita dan tooltip ukuran teks | Assertion terpenuhi | PASS |
| E2E-017 | mobile: QA-E02 validasi kosong dan format telepon mencegah request | Assertion terpenuhi | PASS |
| E2E-018 | mobile: QA-E03 persetujuan dan pengiriman ke Laravel menghasilkan referensi | Assertion terpenuhi | PASS |
| E2E-019 | mobile: QA-E04 server menolak isian, nilai tetap tersimpan dan error dekat kolom | Assertion terpenuhi | PASS |
| E2E-020 | mobile: QA-E05 double submission hanya mengirim satu request | Assertion terpenuhi | PASS |
| E2E-021 | mobile: QA-E06 admin tetap pratinjau tanpa memberikan akses | Assertion terpenuhi | PASS |
| E2E-022 | mobile: QA-E07 berita dapat dicari dan detail berasal dari respons API | Assertion terpenuhi | PASS |
| E2E-023 | mobile: QA-E08 peta menangani izin lokasi ditolak dan navigasi aktivitas gunung | Assertion terpenuhi | PASS |
| E2E-024 | mobile: QA-E09 panduan mitigasi dan konfirmasi kontak tetap dapat dibuka | Assertion terpenuhi | PASS |
| E2E-025 | desktop: QA-V01 kontak pribadi tersimpan lokal dan ditemukan melalui alias setelah reload | Assertion terpenuhi | PASS |
| E2E-026 | desktop: QA-V02 suara memakai kontak tersimpan, menunggu final dan konfirmasi sebelum meminta dialer | Assertion terpenuhi | PASS |
| E2E-027 | mobile: QA-V01 kontak pribadi tersimpan lokal dan ditemukan melalui alias setelah reload | Assertion terpenuhi | PASS |
| E2E-028 | mobile: QA-V02 suara memakai kontak tersimpan, menunggu final dan konfirmasi sebelum meminta dialer | Assertion terpenuhi | PASS |

## Pemeriksaan tambahan

Kontras tooltip: putih (#FFFFFF) pada #172742 = 14,94:1. Label/ikon bantuan field: #CFD7E2 pada #304358 = 6,99:1. Keduanya dihitung dengan contrast-check.py pada sesi implementasi.

Build JavaScript pada log qa-results/build-web.log: berhasil.

Suara dan kontak: [hasil, skor dan batas verifikasi](VOICE_TEST_RESULTS.md); [perintah dan arsitektur](../voice/README.md).

Peringatan dry run Wasm/TTS: masih ditemukan. Peringatan font Cupertino hilang: ya pada build ini. Evaluasi dan batas ada di [BUILD_WARNINGS.md](BUILD_WARNINGS.md).

Validasi statis workflow: actionlint 1.7.7 PASS; SHA256 7f12f1801bca3d480d67aaf7774f4c2a6359a3ca8eebe382c95c10c9704aa731; shellcheck/pyflakes unavailable, disabled. Ini bukan hasil eksekusi GitHub Actions.

Demonstrasi: UI Mode browser automation: filter QA-E10, Run button, 1/1 passed, action trace displayed; full-suite JSON and HTML SHA256 unchanged; desktop Chromium, no physical device or live map provider verification.. Bukti: `qa-results/ui-smoke.txt`.

Demonstrasi: HTML report browser automation: Passed20/Failed0 visible, QA-E10 detail and Test Steps opened; original full-suite report preserved; no physical-device or hosted CI verification.. Bukti: `qa-results/html-smoke.txt`.

Demonstrasi: Headed Chromium Pixel 7 emulation: QA-E02 PASS; same assertions, not a physical phone; full-suite report unchanged. Bukti: `qa-results/headed-smoke.txt`.

Audit 25 SKIP awal: 15 kasus diaktifkan kembali; 10 kasus legacy tetap SKIP, tidak dihapus atau dihitung PASS. Alasan per kasus dan penyesuaian assertion terhadap UI aktual dijelaskan di [MAP_SKIP_AUDIT.md](MAP_SKIP_AUDIT.md). Panduan eksekusi/demonstrasi: [RUNNING_TESTS.md](RUNNING_TESTS.md). Status per skenario HP fisik: [ANDROID_MANUAL_CHECKLIST.md](ANDROID_MANUAL_CHECKLIST.md). Pemeriksaan ADB, build/install dan hasil ucapan STT dicatat terpisah pada [ANDROID_STT_FIX](../voice/ANDROID_STT_FIX.md); pemeriksaan setup tidak membuktikan seluruh checklist berhasil.

- Pengujian ulang Formulir web: PASS. Bukti: `qa-results/affected-web.txt`. Skenario yang sama tidak dihitung dua kali pada total di atas.

- Pengujian ulang Formulir mobile: PASS. Bukti: `qa-results/affected-mobile.txt`. Skenario yang sama tidak dihitung dua kali pada total di atas.

## Batas verifikasi

- E2E menggunakan build ranah_web pada Chromium desktop dan emulasi Pixel 7. Ini bukan pengujian APK/iOS pada HP fisik.
- Respons eksternal BMKG, MAGMA, BIG, InaRISK, OSM dan routing diuji dengan fixture/fake pada tes integrasi; ketersediaan layanan langsung tidak disimpulkan dari PASS.
- Login/logout admin, pengelolaan status pengaduan, dan CRUD admin belum tersedia pada backend. Batas akses yang tersedia diuji; fitur baru tidak dibuat.
- Database PHPUnit adalah SQLite :memory:. Database dan storage E2E berada di qa-results/api-* dan tidak memakai database aplikasi.
- Workflow GitHub Actions baru disiapkan; eksekusi di GitHub belum dilakukan dalam sesi lokal ini.
- Pemeriksaan visual dan aksesibilitas berlaku pada skenario dan ukuran layar yang diuji; belum merupakan audit WCAG seluruh aplikasi.

## File dalam working tree

Daftar berikut diambil dari git diff dan file belum terlacak saat laporan dibuat.

- `docs/qa/ANDROID_MANUAL_CHECKLIST.md`
- `docs/qa/BUILD_WARNINGS.md`
- `docs/qa/RUNNING_TESTS.md`
- `docs/qa/TEST_CASES.md`
- `docs/qa/TEST_RESULTS.md`
- `docs/qa/VALIDATION_RULES.md`
- `docs/qa/VOICE_TEST_RESULTS.md`
- `docs/voice/DEVICE_TESTING.md`
- `docs/voice/README.md`
- `packages/ranah_accessibility/lib/src/voice_engine.dart`
- `packages/ranah_accessibility/lib/src/voice_navigation_sheet.dart`
- `ranah_mobile/android/app/src/main/kotlin/com/example/ranah_mobile/MainActivity.kt`
- `scripts/qa-report.mjs`
- `docs/voice/ANDROID_STT_FIX.md`
- `packages/ranah_accessibility/lib/src/voice_recognition_failure.dart`
- `packages/ranah_accessibility/test/device_voice_engine_test.dart`
