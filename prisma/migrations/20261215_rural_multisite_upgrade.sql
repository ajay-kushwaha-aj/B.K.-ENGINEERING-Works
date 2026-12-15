-- Rural-First & Multi-Site Sugar Factory ERP Upgrade Migration (Idempotent)

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'WorkShift') THEN
    CREATE TYPE "WorkShift" AS ENUM ('DAY', 'NIGHT', 'GENERAL');
  END IF;
END $$;

ALTER TABLE public."Attendance"
  ADD COLUMN IF NOT EXISTS "shift" "WorkShift" NOT NULL DEFAULT 'DAY';

ALTER TABLE public."Expense"
  ADD COLUMN IF NOT EXISTS "siteId" text REFERENCES public."Site"(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS "receiptUrl" text,
  ADD COLUMN IF NOT EXISTS "createdByUserId" text,
  ADD COLUMN IF NOT EXISTS "createdByName" text;

CREATE TABLE IF NOT EXISTS public."WorkerAdvance" (
  "id" text PRIMARY KEY,
  "workerId" text NOT NULL REFERENCES public."Worker"(id) ON DELETE CASCADE,
  "siteId" text REFERENCES public."Site"(id) ON DELETE SET NULL,
  "amount" numeric(65,30) NOT NULL,
  "date" timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "mode" "PaymentMode" NOT NULL DEFAULT 'CASH',
  "notes" text,
  "settledInSlipId" text REFERENCES public."SalarySlip"(id) ON DELETE SET NULL,
  "createdByUserId" text,
  "createdByName" text,
  "createdAt" timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS public."SiteProgressLog" (
  "id" text PRIMARY KEY,
  "siteId" text NOT NULL REFERENCES public."Site"(id) ON DELETE CASCADE,
  "date" timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "workSummary" text NOT NULL,
  "photoUrl" text,
  "workersCount" integer,
  "createdByUserId" text NOT NULL,
  "createdByName" text NOT NULL,
  "createdAt" timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS "WorkerAdvance_workerId_date_idx" ON public."WorkerAdvance"("workerId", "date");
CREATE INDEX IF NOT EXISTS "WorkerAdvance_siteId_date_idx" ON public."WorkerAdvance"("siteId", "date");
CREATE INDEX IF NOT EXISTS "SiteProgressLog_siteId_date_idx" ON public."SiteProgressLog"("siteId", "date");
CREATE INDEX IF NOT EXISTS "Expense_siteId_date_idx" ON public."Expense"("siteId", "date");

ALTER TABLE public."WorkerAdvance" DISABLE ROW LEVEL SECURITY;
ALTER TABLE public."SiteProgressLog" DISABLE ROW LEVEL SECURITY;
