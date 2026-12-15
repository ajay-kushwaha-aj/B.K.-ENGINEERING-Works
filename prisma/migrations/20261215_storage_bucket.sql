INSERT INTO storage.buckets (id, name, public)
VALUES ('site-uploads', 'site-uploads', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname = 'Public read site-uploads'
  ) THEN
    CREATE POLICY "Public read site-uploads"
      ON storage.objects FOR SELECT
      USING (bucket_id = 'site-uploads');
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname = 'Authenticated upload site-uploads'
  ) THEN
    CREATE POLICY "Authenticated upload site-uploads"
      ON storage.objects FOR INSERT TO authenticated
      WITH CHECK (bucket_id = 'site-uploads');
  END IF;
END $$;
