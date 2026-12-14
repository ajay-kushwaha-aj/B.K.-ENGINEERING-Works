"use client";

import * as React from "react";
import { useRouter } from "next/navigation";
import { Logo } from "@/components/ui/logo";

export default function RootPage() {
  const router = useRouter();

  React.useEffect(() => {
    const settings = localStorage.getItem("bk_company_settings");
    if (!settings) {
      const companyDetails = {
        name: "B.K. ENGINEERING WORKS",
        tagline: "INDUSTRIAL ERECTION, PIPING & STRUCTURAL FABRICATION",
        gstin: "29LOWPS6575M1Z6",
        pan: "LOWPS6575M",
        address: "No.06/1, Indira Nagar, Koppa, Mandya, Karnataka-571425.",
        email: "bksinghakbk9890@gmail.com",
        phone: "9890990036",
        website: "https://bkengineering.com",
        bankName: "State Bank of India",
        bankAccount: "30001010101",
        ifsc: "SBIN0000213",
        upiId: "bksinghakbk9890@sbi",
        invoicePrefix: "BK",
        state: "Karnataka",
        termsDefault:
          "1. Interest @ 18% p.a. will be charged for delayed payment beyond 30 days.\n2. Any dispute subject to local jurisdiction only.\n3. Goods once sold will not be taken back.",
      };
      localStorage.setItem("bk_company_settings", JSON.stringify(companyDetails));
    }

    const session = localStorage.getItem("bk_session");
    if (!session) {
      const defaultSession = {
        user: { id: "admin-1", email: "owner@bk.com", name: "Ajay Kumar", role: "ADMIN" },
        token: "dev-token",
      };
      localStorage.setItem("bk_session", JSON.stringify(defaultSession));
    }
    router.push("/dashboard");
  }, [router]);

  return (
    <div className="flex-1 flex flex-col items-center justify-center min-h-screen bg-background text-foreground px-4">
      <div className="text-center flex flex-col items-center gap-4 max-w-sm">
        <Logo size={72} showText={false} />
        <div className="space-y-1">
          <h1 className="text-xl font-semibold tracking-tight text-foreground">
            B.K. Engineering Works
          </h1>
          <p className="text-xs font-medium text-amber-600 dark:text-amber-400">
            Industrial Erection, Piping & Structural Fabrication
          </p>
        </div>
        <div className="flex items-center gap-2 text-xs text-muted-foreground mt-2">
          <svg className="animate-spin h-4 w-4 text-primary" fill="none" viewBox="0 0 24 24">
            <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
            <path
              className="opacity-75"
              fill="currentColor"
              d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
            />
          </svg>
          <span>Loading ERP workspace...</span>
        </div>
      </div>
    </div>
  );
}
