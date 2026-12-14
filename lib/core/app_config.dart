class AppConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://puxxntpotgzjtqbhqzlw.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_CKys5YwbxVRQoip7H5nENw_w6zod-dp',
  );

  // Replace with your active n8n Production webhook base URL (no trailing slash)
  static const String n8nBaseUrl = String.fromEnvironment(
    'N8N_BASE_URL',
    defaultValue: 'https://skipz07.app.n8n.cloud/webhook/generate-plan',
  );

  static String get generatePlanUrl => '$n8nBaseUrl/generate-plan';
  static String get confirmPlanUrl => '$n8nBaseUrl/confirm-plan';
  static String get ingestDocUrl => '$n8nBaseUrl/ingest';
  static String get askProjectUrl => '$n8nBaseUrl/ask';

  static const String storageBucket = 'project-docs';
}
