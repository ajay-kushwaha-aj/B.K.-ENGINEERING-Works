"use client";

import * as React from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Navigation } from "@/components/navigation";
import { useRealtimeSync } from "@/lib/use-realtime-sync";
import { Button } from "@/components/ui/button";
import { Card, CardHeader, CardTitle, CardContent } from "@/components/ui/card";
import { Input, Textarea } from "@/components/ui/input";
import {
  Award,
  Plus,
  Search,
  Download,
  Printer,
  ExternalLink,
  Trash2,
  Calendar,
  Briefcase,
  User,
  Building,
  CheckCircle2,
  Loader2,
  X,
  Eye,
  FileText,
  Clock,
  ShieldCheck,
  Sparkles,
  ChevronRight,
  Filter,
  QrCode,
  Check,
  RefreshCw,
  BadgeCheck,
} from "lucide-react";
import { generateCertificateQrDataUrl } from "@/lib/certificate-qr";
import { formatEmployeeId } from "shared";

// Duration calculator utility
function calculateDuration(startDateStr: string, endDateStr?: string | null, isCurrent?: boolean): string {
  if (!startDateStr) return "";
  const start = new Date(startDateStr);
  const end = isCurrent || !endDateStr ? new Date() : new Date(endDateStr);

  if (isNaN(start.getTime()) || isNaN(end.getTime()) || end < start) {
    return "";
  }

  let years = end.getFullYear() - start.getFullYear();
  let months = end.getMonth() - start.getMonth();
  let days = end.getDate() - start.getDate();

  if (days < 0) {
    months -= 1;
    const prevMonthDays = new Date(end.getFullYear(), end.getMonth(), 0).getDate();
    days += prevMonthDays;
  }

  if (months < 0) {
    years -= 1;
    months += 12;
  }

  const parts: string[] = [];
  if (years > 0) parts.push(`${years} ${years === 1 ? "Year" : "Years"}`);
  if (months > 0) parts.push(`${months} ${months === 1 ? "Month" : "Months"}`);
  if (days > 0 && years === 0) parts.push(`${days} ${days === 1 ? "Day" : "Days"}`);

  if (parts.length === 0) return "Less than a month";
  return parts.join(", ");
}

function formatDateDisplay(d: string | Date | null | undefined): string {
  if (!d) return "—";
  const dateObj = new Date(d);
  if (isNaN(dateObj.getTime())) return String(d);
  return dateObj.toLocaleDateString("en-IN", {
    day: "2-digit",
    month: "short",
    year: "numeric",
  });
}

const CONDUCT_PRESETS = [
  "During the tenure with us, their performance, conduct, and character were found to be exemplary, diligent, and sincere.",
  "During their service period, we found them to be extremely hardworking, honest, technically proficient, and dedicated to their duties.",
  "During the tenure with our organization, they demonstrated excellent technical workmanship, professional integrity, and high discipline.",
  "During their employment, they exhibited commendable initiative, leadership qualities, punctuality, and good moral character.",
];

function CertificatesContent() {
  const searchParams = useSearchParams();
  const prefillWorkerId = searchParams.get("workerId");

  const [certificates, setCertificates] = React.useState<any[]>([]);
  const [workers, setWorkers] = React.useState<any[]>([]);
  const [companySettings, setCompanySettings] = React.useState<any>(null);

  const [search, setSearch] = React.useState("");
  const [isLoading, setIsLoading] = React.useState(true);
  const [isMounted, setIsMounted] = React.useState(false);
  const [downloadingId, setDownloadingId] = React.useState<string | null>(null);

  // Modal states
  const [isModalOpen, setIsModalOpen] = React.useState(false);
  const [previewCert, setPreviewCert] = React.useState<any | null>(null);
  const [previewLayout, setPreviewLayout] = React.useState<"landscape" | "portrait">("landscape");
  const [previewQrUrl, setPreviewQrUrl] = React.useState<string | null>(null);
  const [isSubmitting, setIsSubmitting] = React.useState(false);

  // Form Fields
  const [selectedWorkerId, setSelectedWorkerId] = React.useState("");
  const [certificateNo, setCertificateNo] = React.useState("");
  const [employeeName, setEmployeeName] = React.useState("");
  const [fatherName, setFatherName] = React.useState("");
  const [employeeCode, setEmployeeCode] = React.useState("");
  const [designation, setDesignation] = React.useState("");
  const [department, setDepartment] = React.useState("");
  const [joiningDate, setJoiningDate] = React.useState("");
  const [relievingDate, setRelievingDate] = React.useState("");
  const [isCurrentlyWorking, setIsCurrentlyWorking] = React.useState(false);
  const [workDuration, setWorkDuration] = React.useState("");
  const [conductRemark, setConductRemark] = React.useState(CONDUCT_PRESETS[0]);
  const [issuedDate, setIssuedDate] = React.useState(new Date().toISOString().split("T")[0]);
  const [signatoryName, setSignatoryName] = React.useState("Birendra Kumar Singh");
  const [signatoryDesignation, setSignatoryDesignation] = React.useState("Managing Director / Authorised Signatory");
  const [notes, setNotes] = React.useState("");
  const [layoutChoice, setLayoutChoice] = React.useState<"landscape" | "portrait">("landscape");

  React.useEffect(() => {
    setIsMounted(true);

    // Load company settings
    const local = localStorage.getItem("bk_company_settings");
    if (local) {
      try {
        setCompanySettings(JSON.parse(local));
      } catch (e) {
        console.error("Failed to parse local company settings:", e);
      }
    }

    // Load workers
    fetch("/api/workers")
      .then((res) => res.json())
      .then((data) => {
        if (Array.isArray(data)) setWorkers(data);
      })
      .catch((err) => console.error("Failed to fetch workers:", err));
  }, []);

  const fetchCertificates = React.useCallback(async () => {
    setIsLoading(true);
    try {
      const q = search ? `?search=${encodeURIComponent(search)}` : "";
      const res = await fetch(`/api/certificates${q}`);
      if (res.ok) {
        const data = await res.json();
        setCertificates(Array.isArray(data) ? data : []);
      }
    } catch (err) {
      console.error("Failed to load certificates:", err);
    } finally {
      setIsLoading(false);
    }
  }, [search]);

  React.useEffect(() => {
    fetchCertificates();
  }, [fetchCertificates]);

  useRealtimeSync(["ExperienceCertificate", "Worker"], fetchCertificates);

  // Fetch auto-generated next sequential certificate number
  const fetchNextSerial = React.useCallback(async (): Promise<string> => {
    try {
      const res = await fetch("/api/certificates?action=next-serial");
      if (res.ok) {
        const data = await res.json();
        if (data.nextSerial) {
          setCertificateNo(data.nextSerial);
          return data.nextSerial;
        }
      }
    } catch (e) {
      console.error("Failed to fetch next serial:", e);
    }
    const fallback = `BK/${new Date().getFullYear()}/0001`;
    setCertificateNo(fallback);
    return fallback;
  }, []);

  // Generate QR code for preview certificate
  React.useEffect(() => {
    if (previewCert) {
      generateCertificateQrDataUrl({
        certificateNo: previewCert.certificateNo,
        employeeName: previewCert.employeeName,
        designation: previewCert.designation,
        department: previewCert.department,
        joiningDate: previewCert.joiningDate,
        relievingDate: previewCert.relievingDate,
        isCurrentlyWorking: previewCert.isCurrentlyWorking,
        workDuration: previewCert.workDuration,
        issuedDate: previewCert.issuedDate,
        companyName: companySettings?.name || "B.K. ENGINEERING WORKS",
        signatoryName: previewCert.signatoryName || "Authorised Signatory",
      }).then(setPreviewQrUrl);
    } else {
      setPreviewQrUrl(null);
    }
  }, [previewCert, companySettings]);

  // Handle auto-prefill when opened with ?workerId=...
  React.useEffect(() => {
    if (prefillWorkerId && workers.length > 0) {
      const matched = workers.find((w) => w.id === prefillWorkerId);
      if (matched) {
        fetchNextSerial().then(() => {
          handleSelectWorker(matched.id, workers);
          setIsModalOpen(true);
        });
      }
    }
  }, [prefillWorkerId, workers, fetchNextSerial]);

  // Auto-recalculate tenure when joining date or relieving date changes
  React.useEffect(() => {
    if (joiningDate) {
      const dur = calculateDuration(joiningDate, relievingDate, isCurrentlyWorking);
      setWorkDuration(dur);
    }
  }, [joiningDate, relievingDate, isCurrentlyWorking]);

  const handleSelectWorker = (workerId: string, workersList: any[] = workers) => {
    setSelectedWorkerId(workerId);
    if (!workerId) {
      return;
    }

    const w = workersList.find((item) => item.id === workerId);
    if (w) {
      // 1. Pull all employee information from the employee section
      setEmployeeName(w.name || "");
      setFatherName(w.fatherName || "");
      setDesignation(w.designation || ""); // Employee post
      setDepartment(w.department || "Heavy Fabrication & Site Erection");
      const workerIndex = workers.findIndex((item) => item.id === w.id);
      setEmployeeCode(w.employeeCode || formatEmployeeId(w.joiningDate, workerIndex >= 0 ? workerIndex + 1 : 1));

      // 2. Dates & Work Duration
      let joinStr = "";
      if (w.joiningDate) {
        joinStr = new Date(w.joiningDate).toISOString().split("T")[0];
        setJoiningDate(joinStr);
      }

      const isCurrent = w.status === "ACTIVE" || w.status === "ON_LEAVE";
      setIsCurrentlyWorking(isCurrent);

      let relieveStr = "";
      if (isCurrent) {
        setRelievingDate("");
      } else {
        relieveStr = new Date().toISOString().split("T")[0];
        setRelievingDate(relieveStr);
      }

      if (joinStr) {
        const computedTenure = calculateDuration(joinStr, isCurrent ? null : relieveStr, isCurrent);
        setWorkDuration(computedTenure);
      }

      // 3. Ensure Certificate Serial No. is generated
      if (!certificateNo) {
        fetchNextSerial();
      }
    }
  };

  const handleOpenCreateModal = (targetWorkerId?: string | React.MouseEvent) => {
    // 1. Fetch next sequential serial number from API
    fetchNextSerial();

    // 2. Reset or pre-fill with target employee
    if (typeof targetWorkerId === "string" && targetWorkerId) {
      handleSelectWorker(targetWorkerId, workers);
    } else {
      setSelectedWorkerId("");
      setEmployeeName("");
      setFatherName("");
      setEmployeeCode(formatEmployeeId(new Date(), workers.length + 1));
      setDesignation("");
      setDepartment("Fabrication & Erection");
      setJoiningDate("");
      setRelievingDate("");
      setIsCurrentlyWorking(false);
      setWorkDuration("");
    }

    setConductRemark(CONDUCT_PRESETS[0]);
    setIssuedDate(new Date().toISOString().split("T")[0]);
    setSignatoryName(companySettings?.name ? "Birendra Kumar Singh" : "Birendra Kumar Singh");
    setSignatoryDesignation("Managing Director / Authorised Signatory");
    setNotes("");
    setIsModalOpen(true);
  };

  const handleFormSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!employeeName.trim() || !designation.trim() || !joiningDate) {
      alert("Please fill in Employee Name, Designation, and Joining Date.");
      return;
    }

    setIsSubmitting(true);
    try {
      const payload = {
        certificateNo: certificateNo.trim() || undefined,
        workerId: selectedWorkerId || null,
        employeeName: employeeName.trim(),
        fatherName: fatherName.trim() || null,
        employeeCode: employeeCode.trim() || null,
        designation: designation.trim(),
        department: department.trim() || null,
        joiningDate: new Date(joiningDate).toISOString(),
        relievingDate: isCurrentlyWorking
          ? null
          : relievingDate
          ? new Date(relievingDate).toISOString()
          : null,
        isCurrentlyWorking,
        workDuration: workDuration.trim() || null,
        conductRemark: conductRemark.trim() || null,
        issuedDate: new Date(issuedDate).toISOString(),
        signatoryName: signatoryName.trim() || "Birendra Kumar Singh",
        signatoryDesignation: signatoryDesignation.trim() || "Authorised Signatory",
        notes: notes.trim() || null,
      };

      const res = await fetch("/api/certificates", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });

      if (!res.ok) {
        const errJson = await res.json();
        throw new Error(errJson.error || "Failed to generate certificate");
      }

      const created = await res.json();
      setIsModalOpen(false);
      await fetchCertificates();
      // Open preview right away for immediate verification
      setPreviewCert(created);
    } catch (err: any) {
      console.error(err);
      alert(err.message || "An error occurred while saving the certificate.");
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleDeleteCertificate = async (id: string, certNo: string) => {
    if (!confirm(`Are you sure you want to delete certificate ${certNo}? This cannot be undone.`)) {
      return;
    }

    try {
      const res = await fetch(`/api/certificates/${id}`, {
        method: "DELETE",
      });
      if (res.ok) {
        fetchCertificates();
      } else {
        alert("Failed to delete certificate");
      }
    } catch (err) {
      console.error(err);
      alert("Error deleting certificate");
    }
  };

  const handleDownloadPdf = async (cert: any, chosenLayout: "landscape" | "portrait" = "landscape") => {
    try {
      setDownloadingId(cert.id);
      const { pdf } = await import("@react-pdf/renderer");
      const { ExperienceCertificatePdfDocument } = await import(
        "@/components/experience-certificate-pdf"
      );

      const qrDataUrl = await generateCertificateQrDataUrl({
        certificateNo: cert.certificateNo,
        employeeName: cert.employeeName,
        designation: cert.designation,
        department: cert.department,
        joiningDate: cert.joiningDate,
        relievingDate: cert.relievingDate,
        isCurrentlyWorking: cert.isCurrentlyWorking,
        workDuration: cert.workDuration,
        issuedDate: cert.issuedDate,
        companyName: companySettings?.name || "B.K. ENGINEERING WORKS",
        signatoryName: cert.signatoryName || "Authorised Signatory",
      });

      const doc = (
        <ExperienceCertificatePdfDocument
          cert={cert}
          companySettings={companySettings}
          layout={chosenLayout}
          qrDataUrl={qrDataUrl}
        />
      );

      const blob = await pdf(doc).toBlob();
      const url = URL.createObjectURL(blob);
      const link = document.createElement("a");
      link.href = url;
      link.download = `Experience_Certificate_${cert.employeeName.replace(/\s+/g, "_")}_${
        cert.certificateNo.replace(/\//g, "-") || "cert"
      }.pdf`;
      link.click();
      URL.revokeObjectURL(url);
    } catch (err) {
      console.error("PDF generation error:", err);
      alert("Failed to generate PDF. Check console for details.");
    } finally {
      setDownloadingId(null);
    }
  };

  const handlePrintPdf = async (cert: any, chosenLayout: "landscape" | "portrait" = "landscape") => {
    try {
      const { pdf } = await import("@react-pdf/renderer");
      const { ExperienceCertificatePdfDocument } = await import(
        "@/components/experience-certificate-pdf"
      );

      const qrDataUrl = await generateCertificateQrDataUrl({
        certificateNo: cert.certificateNo,
        employeeName: cert.employeeName,
        designation: cert.designation,
        department: cert.department,
        joiningDate: cert.joiningDate,
        relievingDate: cert.relievingDate,
        isCurrentlyWorking: cert.isCurrentlyWorking,
        workDuration: cert.workDuration,
        issuedDate: cert.issuedDate,
        companyName: companySettings?.name || "B.K. ENGINEERING WORKS",
        signatoryName: cert.signatoryName || "Authorised Signatory",
      });

      const doc = (
        <ExperienceCertificatePdfDocument
          cert={cert}
          companySettings={companySettings}
          layout={chosenLayout}
          qrDataUrl={qrDataUrl}
        />
      );

      const blob = await pdf(doc).toBlob();
      const url = URL.createObjectURL(blob);

      const printWindow = window.open("", "_blank");
      if (printWindow) {
        printWindow.document.write(`
          <html>
            <head>
              <title>Experience Certificate - ${cert.employeeName}</title>
              <style>
                body, html { margin: 0; padding: 0; height: 100%; overflow: hidden; background: #525659; }
                iframe { width: 100%; height: 100%; border: none; }
              </style>
            </head>
            <body>
              <iframe id="pdfFrame" src="${url}"></iframe>
              <script>
                window.onload = function() {
                  setTimeout(function() {
                    try {
                      var frame = document.getElementById('pdfFrame');
                      frame.contentWindow.focus();
                      frame.contentWindow.print();
                    } catch(e) {
                      window.print();
                    }
                  }, 800);
                }
              </script>
            </body>
          </html>
        `);
      }
    } catch (err) {
      console.error("Printing error:", err);
      alert("Failed to prepare certificate for printing.");
    }
  };

  return (
    <Navigation>
      <div className="space-y-6 max-w-7xl mx-auto pb-12">
        {/* ─── CLEAN, PROFESSIONAL HEADER ─── */}
        <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 pb-1">
          <div>
            <h1 className="text-2xl sm:text-3xl font-extrabold tracking-tight text-foreground flex items-center gap-2.5">
              <Award className="text-[#1E3A8A]" size={28} />
              Experience Certificates
              <span className="text-xs bg-slate-100 text-slate-800 border border-slate-200 dark:bg-slate-800 dark:text-slate-200 dark:border-slate-700 px-2.5 py-0.5 rounded-full font-mono font-semibold">
                {certificates.length}
              </span>
            </h1>
            <p className="mt-1 text-xs sm:text-sm text-muted-foreground">
              Generate, manage, and verify official employment experience certificates with QR authentication.
            </p>
          </div>

          <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2.5 w-full sm:w-auto">
            {workers.length > 0 && (
              <select
                onChange={(e) => {
                  if (e.target.value) {
                    handleOpenCreateModal(e.target.value);
                    e.target.value = "";
                  }
                }}
                className="h-10 rounded-xl border border-border bg-card px-3 text-xs font-semibold text-foreground focus:outline-none focus:ring-2 focus:ring-primary/40 cursor-pointer shadow-2xs hover:border-primary/50 transition-colors w-full sm:w-auto truncate"
                defaultValue=""
              >
                <option value="" disabled>
                  ⚡ Auto-fill from Employee...
                </option>
                {workers.map((w) => (
                  <option key={w.id} value={w.id}>
                    {w.name} — {w.designation}
                  </option>
                ))}
              </select>
            )}

            <Button
              onClick={() => handleOpenCreateModal()}
              className="h-10 flex items-center justify-center gap-2 font-semibold shadow-xs px-4 w-full sm:w-auto"
            >
              <Plus size={16} className="shrink-0" />
              <span>Issue Certificate</span>
            </Button>
          </div>
        </div>


        {/* Search & Filter Bar */}
        <div className="flex flex-col sm:flex-row gap-3 items-center justify-between bg-card p-3 rounded-xl border border-border">
          <div className="relative w-full sm:w-80">
            <Search className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground" size={16} />
            <input
              type="text"
              placeholder="Search by name, post, serial no..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              className="h-10 w-full pl-9 pr-4 rounded-lg bg-background border border-border text-sm focus:outline-none focus:ring-1 focus:ring-primary"
            />
          </div>

          <div className="flex items-center gap-2 text-xs text-muted-foreground">
            <span>Showing {certificates.length} issued certificate(s)</span>
          </div>
        </div>

        {/* Certificates List View */}
        {isLoading ? (
          <div className="flex items-center justify-center py-20">
            <Loader2 className="animate-spin text-primary" size={36} />
          </div>
        ) : certificates.length === 0 ? (
          <div className="text-center py-20 border border-dashed border-border rounded-2xl bg-card/40 p-8">
            <Award className="mx-auto text-muted-foreground/40 mb-3" size={54} />
            <h3 className="text-lg font-bold text-foreground">No Experience Certificates Yet</h3>
            <p className="text-sm text-muted-foreground max-w-md mx-auto mt-1 mb-6">
              Create professional, authorized experience certificates with serial number, company logo, employee designation, and tenure.
            </p>
            <Button onClick={() => handleOpenCreateModal()} className="gap-2">
              <Plus size={16} /> Generate First Certificate
            </Button>
          </div>
        ) : (
          <>
            {/* Desktop Table */}
            <div className="hidden md:block overflow-hidden rounded-xl border border-border bg-card shadow-sm">
              <table className="w-full text-left border-collapse">
                <thead>
                  <tr className="border-b border-border bg-muted/40 text-xs font-bold uppercase tracking-wider text-muted-foreground">
                    <th className="py-3 px-4">Serial No.</th>
                    <th className="py-3 px-4">Employee Details</th>
                    <th className="py-3 px-4">Employee Post / Role</th>
                    <th className="py-3 px-4">Work Duration</th>
                    <th className="py-3 px-4">Issue Date</th>
                    <th className="py-3 px-4 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/60 text-sm">
                  {certificates.map((cert) => (
                    <tr key={cert.id} className="hover:bg-muted/20 transition-colors">
                      <td className="py-3.5 px-4 font-mono font-semibold text-primary">
                        {cert.certificateNo}
                      </td>
                      <td className="py-3.5 px-4">
                        <div className="font-semibold text-foreground">{cert.employeeName}</div>
                        {cert.fatherName && (
                          <div className="text-xs text-muted-foreground">
                            S/o {cert.fatherName}
                          </div>
                        )}
                        {cert.employeeCode && (
                          <div className="text-xs font-mono text-muted-foreground">
                            ID: {/^BK-EMP-\d{5}$/.test(cert.employeeCode) ? cert.employeeCode : formatEmployeeId(cert.joiningDate, 1)}
                          </div>
                        )}
                      </td>
                      <td className="py-3.5 px-4">
                        <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-primary/10 text-primary border border-primary/20">
                          {cert.designation}
                        </span>
                        {cert.department && (
                          <div className="text-xs text-muted-foreground mt-0.5">
                            {cert.department}
                          </div>
                        )}
                      </td>
                      <td className="py-3.5 px-4">
                        <div className="font-medium text-foreground">
                          {cert.workDuration || "Completed"}
                        </div>
                        <div className="text-xs text-muted-foreground">
                          {formatDateDisplay(cert.joiningDate)} &rarr;{" "}
                          {cert.isCurrentlyWorking ? (
                            <span className="text-emerald-600 font-medium">Currently Working</span>
                          ) : (
                            formatDateDisplay(cert.relievingDate)
                          )}
                        </div>
                      </td>
                      <td className="py-3.5 px-4 text-muted-foreground">
                        {formatDateDisplay(cert.issuedDate)}
                      </td>
                      <td className="py-3.5 px-4 text-right">
                        <div className="flex items-center justify-end gap-1.5">
                          <button
                            onClick={() => setPreviewCert(cert)}
                            className="p-2 text-slate-500 hover:text-primary rounded-lg hover:bg-muted transition-colors cursor-pointer"
                            title="Preview Certificate"
                          >
                            <Eye size={17} />
                          </button>

                          {isMounted && (
                            <button
                              onClick={() => handleDownloadPdf(cert, "landscape")}
                              disabled={downloadingId === cert.id}
                              className="p-2 text-slate-500 hover:text-primary rounded-lg hover:bg-muted transition-colors cursor-pointer disabled:opacity-50"
                              title="Download Standard Certificate (A4 Landscape)"
                            >
                              {downloadingId === cert.id ? (
                                <Loader2 size={17} className="animate-spin text-primary" />
                              ) : (
                                <Download size={17} />
                              )}
                            </button>
                          )}

                          <button
                            onClick={() => handlePrintPdf(cert, "landscape")}
                            className="p-2 text-slate-500 hover:text-primary rounded-lg hover:bg-muted transition-colors cursor-pointer"
                            title="Print Certificate"
                          >
                            <Printer size={17} />
                          </button>

                          <Link
                            href={`https://wa.me/?text=${encodeURIComponent(
                              `Dear ${cert.employeeName}, your official Experience Certificate (Ref: ${
                                cert.certificateNo
                              }) for the role of ${cert.designation} at B.K. Engineering Works has been issued.`
                            )}`}
                            target="_blank"
                            className="p-2 text-slate-500 hover:text-emerald-500 rounded-lg hover:bg-muted transition-colors"
                            title="Share via WhatsApp"
                          >
                            <ExternalLink size={17} />
                          </Link>

                          <button
                            onClick={() => handleDeleteCertificate(cert.id, cert.certificateNo)}
                            className="p-2 text-slate-500 hover:text-destructive rounded-lg hover:bg-muted transition-colors cursor-pointer"
                            title="Delete Certificate"
                          >
                            <Trash2 size={17} />
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {/* Mobile Cards */}
            <div className="grid grid-cols-1 gap-3 md:hidden">
              {certificates.map((cert) => (
                <Card key={cert.id} className="border-border">
                  <CardHeader className="p-4 pb-2 flex flex-row items-start justify-between">
                    <div>
                      <span className="font-mono text-xs font-bold text-primary block">
                        {cert.certificateNo}
                      </span>
                      <h3 className="text-base font-bold text-foreground mt-0.5">
                        {cert.employeeName}
                      </h3>
                      <p className="text-xs text-muted-foreground">{cert.designation}</p>
                    </div>
                    <span className="text-xs bg-muted px-2 py-0.5 rounded text-muted-foreground">
                      {formatDateDisplay(cert.issuedDate)}
                    </span>
                  </CardHeader>
                  <CardContent className="p-4 pt-1 space-y-3">
                    <div className="text-xs bg-muted/40 p-2.5 rounded-lg border border-border/50">
                      <div className="flex justify-between py-0.5">
                        <span className="text-muted-foreground">Duration:</span>
                        <span className="font-semibold text-foreground">{cert.workDuration || "—"}</span>
                      </div>
                      <div className="flex justify-between py-0.5">
                        <span className="text-muted-foreground">Period:</span>
                        <span className="text-foreground">
                          {formatDateDisplay(cert.joiningDate)} &rarr;{" "}
                          {cert.isCurrentlyWorking ? "Present" : formatDateDisplay(cert.relievingDate)}
                        </span>
                      </div>
                    </div>

                    <div className="grid grid-cols-3 gap-2 pt-2 border-t border-border">
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => setPreviewCert(cert)}
                        className="gap-1 text-[11px] px-1.5 h-8 justify-center w-full"
                      >
                        <Eye size={12} className="shrink-0" />
                        <span className="truncate">Preview</span>
                      </Button>
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => handleDownloadPdf(cert, "landscape")}
                        className="gap-1 text-[11px] px-1.5 h-8 justify-center w-full"
                      >
                        <Download size={12} className="shrink-0" />
                        <span className="truncate">Download</span>
                      </Button>
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => handlePrintPdf(cert, "landscape")}
                        className="gap-1 text-[11px] px-1.5 h-8 justify-center w-full"
                      >
                        <Printer size={12} className="shrink-0" />
                        <span className="truncate">Print</span>
                      </Button>
                    </div>
                  </CardContent>
                </Card>
              ))}
            </div>
          </>
        )}

        {/* ─── REDESIGNED EXECUTIVE CERTIFICATE GENERATION MODAL ─── */}
        {isModalOpen && (
          <div className="fixed inset-0 bg-black/75 backdrop-blur-md z-50 flex items-center justify-center p-2 sm:p-4 overflow-y-auto">
            <div className="relative bg-card w-full max-w-6xl rounded-2xl shadow-2xl border border-border/80 my-4 overflow-hidden max-h-[95vh] flex flex-col">
              {/* Modal Top Header */}
              <div className="px-5 py-3.5 border-b border-border/80 flex items-center justify-between bg-muted/30">
                <div className="flex items-center gap-2.5">
                  <span className="p-2 rounded-xl bg-primary/10 text-primary border border-primary/20">
                    <Award size={20} />
                  </span>
                  <div>
                    <h2 className="text-sm sm:text-base font-bold text-foreground flex items-center gap-2">
                      Experience Certificate Studio
                      <span className="text-3xs font-mono font-bold text-primary bg-primary/10 px-2 py-0.5 rounded border border-primary/20">
                        {certificateNo || "BK/2026/0001"}
                      </span>
                    </h2>
                    <p className="text-3xs sm:text-2xs text-muted-foreground">
                      Issue verified employment credentials with automated tenure calculation, QR authenticity seal, and corporate signatures.
                    </p>
                  </div>
                </div>

                <div className="flex items-center gap-1.5">
                  <button
                    type="button"
                    onClick={fetchNextSerial}
                    className="text-3xs font-semibold px-2 py-1 rounded-lg border border-border bg-background hover:bg-muted text-muted-foreground flex items-center gap-1 transition-all cursor-pointer"
                    title="Auto-refresh sequential certificate number"
                  >
                    <RefreshCw size={11} className="text-primary" />
                    New Serial
                  </button>
                  <button
                    onClick={() => setIsModalOpen(false)}
                    className="p-1.5 text-muted-foreground hover:text-foreground rounded-lg hover:bg-muted transition-colors ml-1 cursor-pointer"
                  >
                    <X size={18} />
                  </button>
                </div>
              </div>

              {/* Form & Live Preview Grid */}
              <form onSubmit={handleFormSubmit} className="p-4 sm:p-6 overflow-y-auto flex-1">
                <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
                  {/* Left Form Column (7 cols) */}
                  <div className="lg:col-span-7 space-y-4">
                    {/* 1. Fast Employee Selector */}
                    <div className="rounded-xl border border-border/80 bg-muted/20 p-3.5 space-y-2">
                      <div className="flex items-center justify-between text-2xs">
                        <label className="font-bold text-foreground flex items-center gap-1.5">
                          <User size={13} className="text-primary" /> Select Employee to Auto-Fill
                        </label>
                        <span className="text-3xs font-semibold px-2 py-0.5 rounded-full bg-primary/10 text-primary border border-primary/20">
                          Auto-Calculates Tenure
                        </span>
                      </div>
                      <select
                        value={selectedWorkerId}
                        onChange={(e) => handleSelectWorker(e.target.value)}
                        className="h-10 w-full rounded-lg border border-border bg-background px-3 text-xs focus:outline-none focus:ring-1 focus:ring-primary cursor-pointer font-medium shadow-2xs"
                      >
                        <option value="">— Select an employee to auto-fill particulars —</option>
                        {workers.map((w) => (
                          <option key={w.id} value={w.id}>
                            {w.name} — {w.designation} ({w.department || "Operations"})
                          </option>
                        ))}
                      </select>

                      {selectedWorkerId && (
                        <div className="flex items-center justify-between bg-emerald-500/10 border border-emerald-500/20 rounded-lg px-2.5 py-1.5 text-2xs text-emerald-800 dark:text-emerald-300">
                          <span className="flex items-center gap-1.5 font-medium">
                            <CheckCircle2 size={13} className="text-emerald-600 dark:text-emerald-400" />
                            Auto-filled: {employeeName} ({designation})
                          </span>
                          <button
                            type="button"
                            onClick={() => handleSelectWorker("")}
                            className="text-3xs text-muted-foreground hover:text-foreground underline cursor-pointer"
                          >
                            Clear
                          </button>
                        </div>
                      )}
                    </div>

                    {/* 2. Employee Details Grid */}
                    <div className="space-y-3 pt-1">
                      <h4 className="text-xs font-bold uppercase tracking-wider text-muted-foreground flex items-center gap-1.5">
                        <User size={13} className="text-primary" /> Employee Particulars
                      </h4>
                      <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
                        <Input
                          label="Employee Full Name *"
                          required
                          placeholder="e.g. Rajesh Kumar Verma"
                          value={employeeName}
                          onChange={(e) => setEmployeeName(e.target.value)}
                        />
                        <Input
                          label="Father's / Spouse's Name"
                          placeholder="e.g. Shri Mohan Lal Verma"
                          value={fatherName}
                          onChange={(e) => setFatherName(e.target.value)}
                        />
                        <Input
                          label="Employee Post / Designation *"
                          required
                          placeholder="e.g. Senior Fabrication Fitter"
                          value={designation}
                          onChange={(e) => setDesignation(e.target.value)}
                        />
                        <Input
                          label="Department"
                          placeholder="e.g. Structural Fabrication & Site Erection"
                          value={department}
                          onChange={(e) => setDepartment(e.target.value)}
                        />
                        <Input
                          label="Employee ID / Badge No."
                          placeholder={`e.g. BK-EMP-${new Date().getFullYear().toString().slice(-2)}001`}
                          value={employeeCode}
                          onChange={(e) => setEmployeeCode(e.target.value)}
                        />
                        <Input
                          label="Certificate Serial No. *"
                          placeholder={`e.g. BK/${new Date().getFullYear()}/0001`}
                          value={certificateNo}
                          onChange={(e) => setCertificateNo(e.target.value)}
                        />
                      </div>
                    </div>

                    {/* 3. Dates & Tenure Duration */}
                    <div className="space-y-3 pt-3 border-t border-border/60">
                      <h4 className="text-xs font-bold uppercase tracking-wider text-muted-foreground flex items-center gap-1.5">
                        <Calendar size={13} className="text-primary" /> Employment Tenure & Duration
                      </h4>
                      <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
                        <Input
                          label="Joining Date (From) *"
                          type="date"
                          required
                          value={joiningDate}
                          onChange={(e) => setJoiningDate(e.target.value)}
                        />

                        <div>
                          <Input
                            label="Relieving Date (To)"
                            type="date"
                            disabled={isCurrentlyWorking}
                            value={relievingDate}
                            onChange={(e) => setRelievingDate(e.target.value)}
                          />
                          <label className="flex items-center gap-2 mt-2 text-xs text-muted-foreground cursor-pointer select-none">
                            <input
                              type="checkbox"
                              checked={isCurrentlyWorking}
                              onChange={(e) => setIsCurrentlyWorking(e.target.checked)}
                              className="rounded border-border text-primary focus:ring-primary w-4 h-4 cursor-pointer"
                            />
                            <span className="font-medium text-foreground">Currently employed (Till date)</span>
                          </label>
                        </div>

                        <div className="sm:col-span-2">
                          <Input
                            label="Computed Service Duration"
                            placeholder="e.g. 2 Years, 4 Months, 15 Days"
                            value={workDuration}
                            onChange={(e) => setWorkDuration(e.target.value)}
                          />
                        </div>
                      </div>
                    </div>

                    {/* 4. Character & Conduct Presets */}
                    <div className="space-y-2.5 pt-3 border-t border-border/60">
                      <div className="flex items-center justify-between">
                        <h4 className="text-xs font-bold uppercase tracking-wider text-muted-foreground flex items-center gap-1.5">
                          <Sparkles size={13} className="text-primary" /> Character & Work Remarks
                        </h4>
                        <span className="text-3xs text-muted-foreground">Select Preset:</span>
                      </div>

                      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
                        {[
                          "Exemplary & Sincere",
                          "Diligent & Proficient",
                          "High Integrity",
                          "Commendable Conduct",
                        ].map((label, idx) => (
                          <button
                            key={idx}
                            type="button"
                            onClick={() => setConductRemark(CONDUCT_PRESETS[idx])}
                            className={`text-2xs py-1.5 px-2 rounded-lg border text-center transition-all cursor-pointer ${
                              conductRemark === CONDUCT_PRESETS[idx]
                                ? "bg-primary text-primary-foreground border-primary font-bold shadow-xs"
                                : "bg-muted/40 border-border/70 text-muted-foreground hover:bg-muted"
                            }`}
                          >
                            {label}
                          </button>
                        ))}
                      </div>

                      <Textarea
                        rows={2}
                        value={conductRemark}
                        onChange={(e) => setConductRemark(e.target.value)}
                        placeholder="State employee work performance, conduct and character remarks..."
                        className="text-xs"
                      />
                    </div>

                    {/* 5. Authorisation & Layout Format */}
                    <div className="space-y-3 pt-3 border-t border-border/60">
                      <h4 className="text-xs font-bold uppercase tracking-wider text-muted-foreground flex items-center gap-1.5">
                        <ShieldCheck size={13} className="text-primary" /> Authorisation & Print Format
                      </h4>
                      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                        <Input
                          label="Signatory Name *"
                          value={signatoryName}
                          onChange={(e) => setSignatoryName(e.target.value)}
                        />
                        <Input
                          label="Signatory Role *"
                          value={signatoryDesignation}
                          onChange={(e) => setSignatoryDesignation(e.target.value)}
                        />
                        <Input
                          label="Issue Date *"
                          type="date"
                          value={issuedDate}
                          onChange={(e) => setIssuedDate(e.target.value)}
                        />
                      </div>

                      <div className="grid grid-cols-2 gap-3 pt-1">
                        <button
                          type="button"
                          onClick={() => setLayoutChoice("landscape")}
                          className={`p-3 rounded-xl border text-left transition-all cursor-pointer ${
                            layoutChoice === "landscape"
                              ? "bg-primary/10 border-primary text-primary ring-1 ring-primary/40 shadow-xs"
                              : "bg-muted/30 border-border/70 text-muted-foreground hover:bg-muted"
                          }`}
                        >
                          <div className="flex items-center gap-2">
                            <Award size={16} />
                            <span className="text-xs font-bold text-foreground">Standard A4 Landscape</span>
                          </div>
                          <p className="text-3xs text-muted-foreground mt-1">
                            Executive ornamental certificate frame with golden seal
                          </p>
                        </button>

                        <button
                          type="button"
                          onClick={() => setLayoutChoice("portrait")}
                          className={`p-3 rounded-xl border text-left transition-all cursor-pointer ${
                            layoutChoice === "portrait"
                              ? "bg-primary/10 border-primary text-primary ring-1 ring-primary/40 shadow-xs"
                              : "bg-muted/30 border-border/70 text-muted-foreground hover:bg-muted"
                          }`}
                        >
                          <div className="flex items-center gap-2">
                            <FileText size={16} />
                            <span className="text-xs font-bold text-foreground">Standard A4 Portrait</span>
                          </div>
                          <p className="text-3xs text-muted-foreground mt-1">
                            Official corporate executive letterhead format
                          </p>
                        </button>
                      </div>
                    </div>
                  </div>

                  {/* Right Live Mini-Certificate Visualizer (5 cols) */}
                  <div className="lg:col-span-5 hidden lg:block sticky top-2">
                    <div className="rounded-2xl border border-border/80 bg-muted/20 p-4 space-y-3">
                      <div className="flex items-center justify-between">
                        <span className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1.5">
                          <Eye size={14} className="text-primary" /> Live Document Preview
                        </span>
                        <span className="text-3xs font-semibold px-2 py-0.5 rounded-full bg-emerald-500/10 text-emerald-700 dark:text-emerald-300 border border-emerald-500/20">
                          Real-Time Visualizer
                        </span>
                      </div>

                      {/* Certificate Frame Simulation */}
                      <div className="rounded-xl border-2 border-[#1e3a8a] bg-gradient-to-br from-[#ffffff] via-[#fcfbfa] to-[#f8f6f0] text-slate-900 p-4 shadow-md select-none text-left relative overflow-hidden">
                        {/* Faded Background Logo Watermark */}
                        <div className="absolute inset-0 flex items-center justify-center pointer-events-none select-none z-0">
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img
                            src={companySettings?.logoUrl || "/logo.png"}
                            alt="Watermark"
                            className="w-40 h-40 object-contain opacity-[0.06] grayscale contrast-125"
                            onError={(e) => {
                              (e.target as any).style.display = "none";
                            }}
                          />
                        </div>

                        {/* Corner Accents */}
                        <div className="absolute top-1.5 left-1.5 w-4 h-4 border-t-2 border-l-2 border-[#b45309]" />
                        <div className="absolute top-1.5 right-1.5 w-4 h-4 border-t-2 border-r-2 border-[#b45309]" />
                        <div className="absolute bottom-1.5 left-1.5 w-4 h-4 border-b-2 border-l-2 border-[#b45309]" />
                        <div className="absolute bottom-1.5 right-1.5 w-4 h-4 border-b-2 border-r-2 border-[#b45309]" />

                        <div className="border border-[#b45309]/50 rounded-lg p-3.5 space-y-3 bg-white/75">
                          {/* Header */}
                          <div className="flex items-center justify-between border-b border-slate-200 pb-2.5">
                            <div className="flex items-center gap-2 min-w-0">
                              {/* eslint-disable-next-line @next/next/no-img-element */}
                              <img
                                src={companySettings?.logoUrl || "/logo.png"}
                                alt="Logo"
                                className="w-8 h-8 rounded-full border border-slate-200 p-0.5 object-contain bg-white flex-shrink-0"
                                onError={(e) => {
                                  (e.target as any).style.display = "none";
                                }}
                              />
                              <div className="min-w-0">
                                <div className="text-xs font-serif font-black uppercase text-[#1e3a8a] leading-tight truncate">
                                  {companySettings?.name || "B.K. ENGINEERING WORKS"}
                                </div>
                                <div className="text-[8px] font-bold text-amber-800 uppercase tracking-wide truncate mt-0.5">
                                  INDUSTRIAL ERECTION, PIPING & STRUCTURAL FABRICATION
                                </div>
                              </div>
                            </div>
                            <div className="flex-shrink-0 ml-2">
                              <span className="text-[10px] font-mono font-bold text-[#1e3a8a] bg-blue-50 border border-blue-200 px-2 py-0.5 rounded shadow-2xs">
                                {certificateNo || "BK/2026/0001"}
                              </span>
                            </div>
                          </div>

                          {/* Title */}
                          <div className="text-center py-1">
                            <h4 className="text-xs font-serif font-black uppercase tracking-widest text-[#1e3a8a]">
                              Certificate of Experience
                            </h4>
                            <span className="text-[9px] font-bold text-amber-700 uppercase tracking-wider block mt-0.5">
                              TO WHOMSOEVER IT MAY CONCERN
                            </span>
                          </div>

                          {/* Body Text */}
                          <div className="text-xs text-slate-700 leading-relaxed space-y-1.5">
                            <p>
                              This is to solemnly certify that{" "}
                              <strong className="text-[#1e3a8a] font-bold uppercase underline decoration-amber-400 decoration-2 underline-offset-2">
                                {employeeName || "EMPLOYEE FULL NAME"}
                              </strong>
                              {fatherName ? ` S/o Shri ${fatherName}` : ""}, has been employed with us as{" "}
                              <strong className="text-slate-900 font-semibold">{designation || "DESIGNATION"}</strong>
                              {department ? ` (${department})` : ""}.
                            </p>
                          </div>

                          {/* Key Information Box (Specs Plaque) - PROPERLY ALIGNED & UNCONGESTED */}
                          <div className="rounded-lg border border-amber-300/80 bg-gradient-to-r from-amber-50/90 via-amber-50/50 to-amber-50/90 p-2.5 shadow-2xs my-2">
                            <div className="grid grid-cols-2 divide-x divide-amber-200 text-center">
                              <div className="px-2">
                                <span className="text-[9px] font-bold uppercase tracking-wider text-slate-500 block mb-1">
                                  DESIGNATION / ROLE
                                </span>
                                <span className="text-xs font-bold text-[#1e3a8a] block truncate">
                                  {designation || "Welder / Fitter"}
                                </span>
                              </div>
                              <div className="px-2">
                                <span className="text-[9px] font-bold uppercase tracking-wider text-slate-500 block mb-1">
                                  SERVICE DURATION
                                </span>
                                <span className="text-xs font-bold text-amber-900 block truncate">
                                  {workDuration || "Active Service"}
                                </span>
                              </div>
                            </div>
                          </div>

                          {/* Dates Tenure Line */}
                          <div className="text-[10px] text-slate-600 text-center bg-slate-50 border border-slate-200/80 rounded py-1 px-2">
                            Tenure:{" "}
                            <strong className="text-slate-800">
                              {joiningDate ? formatDateDisplay(joiningDate) : "Joining Date"}
                            </strong>{" "}
                            &rarr;{" "}
                            <strong className="text-slate-800">
                              {isCurrentlyWorking
                                ? "Present"
                                : relievingDate
                                ? formatDateDisplay(relievingDate)
                                : "Relieving Date"}
                            </strong>
                          </div>

                          {/* Footer with QR & Signature - PROPERLY SPACED, ZERO CLIPPING */}
                          <div className="flex items-end justify-between border-t border-slate-200 pt-3 mt-2">
                            {/* Left: QR Code & Verification Reference */}
                            <div className="flex items-center gap-2">
                              <div className="w-8 h-8 rounded border border-slate-300 bg-white p-1 flex items-center justify-center shadow-2xs flex-shrink-0">
                                <QrCode size={20} className="text-slate-800" />
                              </div>
                              <div className="leading-tight">
                                <span className="text-[9.5px] font-bold text-emerald-700 flex items-center gap-1">
                                  <ShieldCheck size={11} /> QR Verified
                                </span>
                                <span className="text-[9px] font-mono text-slate-500 block mt-0.5">
                                  Ref: {certificateNo || "BK/2026/0001"}
                                </span>
                              </div>
                            </div>

                            {/* Right: Signature & Seal */}
                            <div className="flex items-center gap-2">
                              <div className="w-6 h-6 rounded-full bg-gradient-to-tr from-amber-600 to-amber-400 text-white flex items-center justify-center shadow-xs flex-shrink-0">
                                <Award size={13} className="text-amber-100" />
                              </div>
                              <div className="text-right">
                                <div className="w-20 h-px bg-slate-400 mb-1 ml-auto" />
                                <div className="text-[11px] font-bold text-slate-900 leading-tight">
                                  {signatoryName || "Birendra Kumar Singh"}
                                </div>
                                <div className="text-[9.5px] text-slate-500 leading-tight mt-0.5">
                                  {signatoryDesignation || "Authorised Signatory"}
                                </div>
                              </div>
                            </div>
                          </div>
                        </div>
                      </div>

                      <div className="text-2xs text-muted-foreground text-center">
                        Print Format: <strong className="text-foreground">{layoutChoice === "landscape" ? "A4 Landscape Frame" : "A4 Portrait Letterhead"}</strong>
                      </div>
                    </div>
                  </div>
                </div>

                {/* Modal Footer Controls */}
                <div className="pt-4 mt-4 border-t border-border/80 flex flex-col sm:flex-row items-stretch sm:items-center justify-between gap-3">
                  <p className="text-3xs text-muted-foreground order-2 sm:order-1 text-center sm:text-left">
                    • Securely logged in the company database with automated sequential tracking.
                  </p>
                  <div className="flex items-center justify-end gap-2 order-1 sm:order-2 w-full sm:w-auto">
                    <Button
                      type="button"
                      variant="outline"
                      size="sm"
                      onClick={() => setIsModalOpen(false)}
                      className="text-xs flex-1 sm:flex-initial justify-center"
                    >
                      Cancel
                    </Button>
                    <Button
                      type="submit"
                      disabled={isSubmitting}
                      className="gap-1.5 text-xs font-semibold bg-gradient-to-r from-blue-950 via-blue-900 to-indigo-950 hover:from-blue-900 hover:to-indigo-900 text-white shadow-xs flex-1 sm:flex-initial justify-center"
                    >
                      {isSubmitting ? (
                        <>
                          <Loader2 size={14} className="animate-spin" /> Generating...
                        </>
                      ) : (
                        <>
                          <CheckCircle2 size={14} /> Issue & Preview Certificate
                        </>
                      )}
                    </Button>
                  </div>
                </div>
              </form>
            </div>
          </div>
        )}

        {/* ─── LIVE CERTIFICATE PREVIEW MODAL ─── */}
        {previewCert && (
          <div className="fixed inset-0 bg-black/80 backdrop-blur-md z-50 flex items-center justify-center p-2 sm:p-4 overflow-y-auto">
            <div className="relative bg-card w-full max-w-5xl rounded-2xl shadow-2xl border border-border my-4 overflow-hidden max-h-[96vh] flex flex-col">
              {/* Header Actions & Format Switcher */}
              <div className="px-4 sm:px-6 py-3 border-b border-border flex flex-wrap items-center justify-between gap-3 bg-muted/60">
                <div className="flex items-center gap-2">
                  <span className="p-1.5 rounded-lg bg-primary/10 text-primary border border-primary/20">
                    <Award size={18} />
                  </span>
                  <div>
                    <h3 className="font-bold text-sm text-foreground flex items-center gap-2">
                      Official Certificate Preview
                      <span className="text-xs font-mono font-bold text-primary bg-primary/10 px-2 py-0.5 rounded">
                        {previewCert.certificateNo || "BK/2026/0001"}
                      </span>
                    </h3>
                  </div>
                </div>

                {/* Layout Format Toggle */}
                <div className="flex items-center gap-1.5 bg-background border border-border p-1 rounded-xl shadow-xs">
                  <button
                    type="button"
                    onClick={() => setPreviewLayout("landscape")}
                    className={`px-3 py-1 rounded-lg text-xs font-semibold flex items-center gap-1.5 transition-all ${
                      previewLayout === "landscape"
                        ? "bg-primary text-primary-foreground shadow-xs"
                        : "text-muted-foreground hover:text-foreground"
                    }`}
                  >
                    <Award size={13} />
                    Landscape Frame
                  </button>
                  <button
                    type="button"
                    onClick={() => setPreviewLayout("portrait")}
                    className={`px-3 py-1 rounded-lg text-xs font-semibold flex items-center gap-1.5 transition-all ${
                      previewLayout === "portrait"
                        ? "bg-primary text-primary-foreground shadow-xs"
                        : "text-muted-foreground hover:text-foreground"
                    }`}
                  >
                    <FileText size={13} />
                    Portrait Letterhead
                  </button>
                </div>

                {/* Download, Print & Close */}
                <div className="flex items-center gap-2">
                  <Button
                    variant="outline"
                    size="sm"
                    onClick={() => handleDownloadPdf(previewCert, previewLayout)}
                    disabled={downloadingId === previewCert.id}
                    className="gap-1.5 text-xs shadow-xs"
                  >
                    {downloadingId === previewCert.id ? (
                      <Loader2 size={13} className="animate-spin" />
                    ) : (
                      <Download size={13} />
                    )}
                    Download PDF
                  </Button>
                  <Button
                    size="sm"
                    onClick={() => handlePrintPdf(previewCert, previewLayout)}
                    className="gap-1.5 text-xs shadow-xs"
                  >
                    <Printer size={13} /> Print Certificate
                  </Button>
                  <button
                    onClick={() => setPreviewCert(null)}
                    className="p-1.5 text-muted-foreground hover:text-foreground rounded-lg hover:bg-muted ml-1"
                    title="Close preview"
                  >
                    <X size={18} />
                  </button>
                </div>
              </div>

              {/* Certificate Paper Simulation (Standard A4 Frame) */}
              <div className="p-3 sm:p-6 md:p-8 overflow-y-auto bg-slate-900/10 dark:bg-slate-950/80 flex items-center justify-center">
                {previewLayout === "landscape" ? (
                  /* ─── CLASSIC A4 LANDSCAPE CERTIFICATE ─── */
                  <div className="w-full max-w-4xl bg-gradient-to-br from-[#ffffff] via-[#fbfaf6] to-[#f9f7f0] text-slate-900 shadow-2xl rounded-sm p-3.5 sm:p-5 border-[7px] border-[#1e3a8a] ring-2 ring-[#b45309] relative select-none">
                    {/* Ornate Corner Accents */}
                    <div className="absolute top-1.5 left-1.5 w-6 h-6 border-t-2 border-l-2 border-[#b45309] pointer-events-none" />
                    <div className="absolute top-1.5 right-1.5 w-6 h-6 border-t-2 border-r-2 border-[#b45309] pointer-events-none" />
                    <div className="absolute bottom-1.5 left-1.5 w-6 h-6 border-b-2 border-l-2 border-[#b45309] pointer-events-none" />
                    <div className="absolute bottom-1.5 right-1.5 w-6 h-6 border-b-2 border-r-2 border-[#b45309] pointer-events-none" />

                    {/* Inner Double Guilloche / Ornamental Frame */}
                    <div className="relative border-2 border-[#b45309]/80 rounded-xs p-5 sm:p-7 overflow-hidden bg-white/75 backdrop-blur-[1px]">
                      {/* Faded Background Logo Watermark */}
                      <div className="absolute inset-0 flex items-center justify-center pointer-events-none select-none z-0 overflow-hidden">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={companySettings?.logoUrl || "/logo.png"}
                          alt="Watermark Logo"
                          className="w-80 sm:w-96 h-80 sm:h-96 object-contain opacity-[0.06] grayscale contrast-125"
                          onError={(e) => {
                            (e.target as any).style.display = "none";
                          }}
                        />
                      </div>

                      {/* Top Bar with Logo & Serial */}
                      <div className="flex justify-between items-start border-b-2 border-[#1e3a8a]/20 pb-4 mb-4 relative z-10">
                        <div className="flex items-center gap-3.5">
                          <div className="w-14 h-14 rounded-lg border-2 border-amber-600/40 p-1 bg-white shadow-sm flex items-center justify-center flex-shrink-0">
                            {/* eslint-disable-next-line @next/next/no-img-element */}
                            <img
                              src={companySettings?.logoUrl || "/logo.png"}
                              alt="Logo"
                              className="max-h-full max-w-full object-contain"
                              onError={(e) => {
                                (e.target as any).style.display = "none";
                              }}
                            />
                          </div>
                          <div>
                            <h2 className="text-xl sm:text-2xl font-serif font-black text-[#1e3a8a] tracking-wide uppercase">
                              {companySettings?.name || "B.K. ENGINEERING WORKS"}
                            </h2>
                            <p className="text-3xs sm:text-2xs font-bold text-amber-900 uppercase tracking-widest mt-0.5">
                              INDUSTRIAL ERECTION, PIPING & STRUCTURAL FABRICATION
                            </p>
                            <p className="text-3xs text-slate-600 mt-1 max-w-md">
                              {companySettings?.address ||
                                "Plot No. 42, Industrial Area, Phase-II, Bangalore, Karnataka - 560058"}
                            </p>
                            <div className="flex items-center gap-2 mt-1 text-3xs font-semibold text-slate-700">
                              <span className="bg-amber-100/80 text-amber-900 px-1.5 py-0.5 rounded border border-amber-300">
                                GSTIN: {companySettings?.gstin || "29AABCB1234F1Z8"}
                              </span>
                              <span className="bg-slate-100 text-slate-800 px-1.5 py-0.5 rounded border border-slate-300">
                                PAN: {companySettings?.pan || "AABCB1234F"}
                              </span>
                            </div>
                          </div>
                        </div>

                        {/* Certificate Serial No. (Strictly BK/YYYY/XXXX) */}
                        <div className="text-right flex flex-col items-end">
                          <div className="bg-gradient-to-r from-amber-50 to-orange-50 border border-amber-400/80 rounded-md px-3 py-1.5 shadow-xs text-right">
                            <span className="text-3xs font-extrabold uppercase text-amber-800 tracking-wider block">
                              Certificate Serial No.
                            </span>
                            <span className="text-sm font-mono font-black text-[#1e3a8a] tracking-wider">
                              {previewCert.certificateNo || "BK/2026/0001"}
                            </span>
                          </div>
                          <p className="text-3xs font-medium text-slate-600 mt-1.5">
                            Date of Issue:{" "}
                            <strong className="text-slate-900">
                              {formatDateDisplay(previewCert.issuedDate)}
                            </strong>
                          </p>
                        </div>
                      </div>

                      {/* Certificate Title */}
                      <div className="text-center my-3 sm:my-4 relative z-10">
                        <h1 className="text-xl sm:text-3xl font-serif font-black uppercase tracking-[0.25em] text-[#1e3a8a] drop-shadow-xs">
                          Certificate of Experience
                        </h1>
                        <div className="flex items-center justify-center gap-3 my-1.5">
                          <div className="w-16 sm:w-28 h-0.5 bg-gradient-to-r from-transparent to-[#b45309]" />
                          <span className="text-amber-600 text-xs sm:text-sm tracking-widest">★ ★ ★</span>
                          <div className="w-16 sm:w-28 h-0.5 bg-gradient-to-l from-transparent to-[#b45309]" />
                        </div>
                        <p className="text-3xs sm:text-2xs font-serif font-bold uppercase tracking-[0.2em] text-slate-600">
                          TO WHOMSOEVER IT MAY CONCERN
                        </p>
                      </div>

                      {/* Certificate Statement Body */}
                      <div className="space-y-3 text-xs sm:text-sm text-slate-800 leading-relaxed text-justify my-4 relative z-10">
                        <p>
                          This is to solemnly certify that{" "}
                          <strong className="text-[#1e3a8a] font-serif font-black uppercase text-sm sm:text-base border-b-2 border-amber-500/70 pb-0.5">
                            Mr./Ms. {previewCert.employeeName}
                          </strong>
                          {previewCert.fatherName && ` S/o Shri ${previewCert.fatherName}`}
                          {previewCert.employeeCode && ` (Employee ID: ${previewCert.employeeCode})`}{" "}
                          has been bonafide employed with our organization,{" "}
                          <strong className="font-bold text-slate-900">
                            {companySettings?.name || "B.K. ENGINEERING WORKS"}
                          </strong>
                          , serving in the capacity of{" "}
                          <strong className="text-[#1e3a8a] font-bold">{previewCert.designation}</strong>
                          {previewCert.department && ` in the ${previewCert.department} department`}.
                        </p>

                        <p>
                          The tenure of their active professional service commenced from{" "}
                          <strong className="text-slate-900 font-bold">
                            {formatDateDisplay(previewCert.joiningDate)}
                          </strong>{" "}
                          and concluded on{" "}
                          <strong className="text-slate-900 font-bold">
                            {previewCert.isCurrentlyWorking
                              ? "Present (Currently Employed)"
                              : formatDateDisplay(previewCert.relievingDate)}
                          </strong>
                          {previewCert.workDuration && (
                            <span>
                              {" "}
                              (Total Service Duration:{" "}
                              <strong className="text-[#1e3a8a]">{previewCert.workDuration}</strong>)
                            </span>
                          )}
                          .
                        </p>

                        {/* Highlight Specifications Strip */}
                        <div className="grid grid-cols-2 sm:grid-cols-4 gap-2.5 bg-gradient-to-r from-amber-50/70 via-slate-50 to-amber-50/70 border border-amber-300/80 rounded-md p-2.5 my-3 shadow-2xs">
                          <div className="text-center border-r border-amber-200/60 last:border-none">
                            <span className="text-3xs uppercase text-slate-500 block font-bold tracking-wider">
                              Employee Name
                            </span>
                            <span className="text-xs font-bold text-slate-900 truncate block">
                              {previewCert.employeeName}
                            </span>
                          </div>
                          <div className="text-center border-r border-amber-200/60 last:border-none">
                            <span className="text-3xs uppercase text-slate-500 block font-bold tracking-wider">
                              Designation / Post
                            </span>
                            <span className="text-xs font-bold text-[#1e3a8a] truncate block">
                              {previewCert.designation}
                            </span>
                          </div>
                          <div className="text-center border-r border-amber-200/60 last:border-none">
                            <span className="text-3xs uppercase text-slate-500 block font-bold tracking-wider">
                              Department
                            </span>
                            <span className="text-xs font-bold text-slate-900 truncate block">
                              {previewCert.department || "Operations"}
                            </span>
                          </div>
                          <div className="text-center">
                            <span className="text-3xs uppercase text-slate-500 block font-bold tracking-wider">
                              Service Tenure
                            </span>
                            <span className="text-xs font-extrabold text-amber-900 truncate block">
                              {previewCert.workDuration || "Completed"}
                            </span>
                          </div>
                        </div>

                        <p className="italic text-slate-700">
                          "{previewCert.conductRemark ||
                            "During the tenure with us, they were found to be sincere, dedicated, honest, and hardworking with excellent professional conduct, exemplary technical competence, and high moral integrity."}
                          "
                        </p>

                        <p>
                          We extend our sincere appreciation for their valuable contributions and wish them continued success and the very best in all their future personal and professional endeavors.
                        </p>
                      </div>

                      {/* Footer Section with Scannable QR Code, Rosette Seal & Signatory */}
                      <div className="flex justify-between items-end border-t-2 border-[#1e3a8a]/20 pt-4 mt-5 relative z-10 gap-3">
                        {/* Verification QR Code */}
                        <div className="flex items-center gap-2.5 max-w-xs">
                          <div className="p-1 bg-white border border-slate-300 rounded shadow-xs flex-shrink-0">
                            {previewQrUrl ? (
                              // eslint-disable-next-line @next/next/no-img-element
                              <img
                                src={previewQrUrl}
                                alt="Verification QR Code"
                                className="w-16 h-16 object-contain"
                              />
                            ) : (
                              <div className="w-16 h-16 bg-slate-100 flex items-center justify-center text-3xs text-slate-400">
                                Generating QR...
                              </div>
                            )}
                          </div>
                          <div className="space-y-0.5 text-slate-600">
                            <div className="flex items-center gap-1 text-2xs font-bold text-[#1e3a8a] uppercase tracking-wider">
                              <ShieldCheck size={13} className="text-amber-600" />
                              <span>Verified Certificate</span>
                            </div>
                            <p className="text-3xs text-slate-500 leading-tight">
                              Scan QR code with any camera to verify official issuance and integrity.
                            </p>
                            <p className="text-3xs font-mono font-bold text-amber-800">
                              Ref: {previewCert.certificateNo || "BK/2026/0001"}
                            </p>
                          </div>
                        </div>

                        {/* Corporate Embossed Seal / Medallion */}
                        <div className="hidden sm:flex flex-col items-center justify-center relative">
                          {companySettings?.sealUrl ? (
                            // eslint-disable-next-line @next/next/no-img-element
                            <img
                              src={companySettings.sealUrl}
                              alt="Official Seal"
                              className="w-20 h-20 object-contain opacity-85 rotate-[-8deg] drop-shadow-sm"
                            />
                          ) : (
                            <div className="relative flex flex-col items-center">
                              {/* Golden Rosette Seal */}
                              <div className="w-16 h-16 rounded-full bg-gradient-to-tr from-amber-600 via-amber-300 to-amber-500 p-0.5 shadow-md flex items-center justify-center">
                                <div className="w-full h-full rounded-full border-2 border-dashed border-amber-900/40 flex flex-col items-center justify-center bg-gradient-to-b from-amber-400 to-amber-600 text-white text-center p-1">
                                  <Award size={18} className="text-amber-100 drop-shadow-xs" />
                                  <span className="text-4xs font-black uppercase tracking-tighter text-amber-50">
                                    OFFICIAL SEAL
                                  </span>
                                </div>
                              </div>
                              {/* Ribbon Tails */}
                              <div className="flex gap-1 -mt-1 pointer-events-none">
                                <div className="w-2.5 h-4 bg-gradient-to-b from-amber-600 to-amber-800 transform -rotate-12" />
                                <div className="w-2.5 h-4 bg-gradient-to-b from-amber-600 to-amber-800 transform rotate-12" />
                              </div>
                            </div>
                          )}
                        </div>

                        {/* Authorised Signatory */}
                        <div className="text-center min-w-[180px]">
                          {companySettings?.signatureUrl ? (
                            // eslint-disable-next-line @next/next/no-img-element
                            <img
                              src={companySettings.signatureUrl}
                              alt="Signature"
                              className="h-10 mx-auto object-contain mb-1"
                            />
                          ) : (
                            <div className="h-9 flex items-center justify-center">
                              <span className="font-serif italic text-sm text-slate-500 font-semibold tracking-wide">
                                Birendra Kumar Singh
                              </span>
                            </div>
                          )}
                          <div className="w-44 h-0.5 bg-gradient-to-r from-transparent via-[#1e3a8a] to-transparent mx-auto mb-1" />
                          <p className="text-3xs font-extrabold uppercase text-[#1e3a8a] tracking-wider">
                            For {companySettings?.name || "B.K. ENGINEERING WORKS"}
                          </p>
                          <p className="text-xs font-bold text-slate-900 mt-0.5">
                            {previewCert.signatoryName || "Birendra Kumar Singh"}
                          </p>
                          <p className="text-3xs font-semibold uppercase text-slate-500">
                            {previewCert.signatoryDesignation || "Authorised Signatory"}
                          </p>
                        </div>
                      </div>
                    </div>
                  </div>
                ) : (
                  /* ─── A4 PORTRAIT LETTERHEAD FORMAT ─── */
                  <div className="w-full max-w-2xl bg-white text-slate-900 shadow-2xl rounded-sm p-6 sm:p-10 border border-slate-300 relative select-none overflow-hidden">
                    {/* Faded Background Logo Watermark */}
                    <div className="absolute inset-0 flex items-center justify-center pointer-events-none select-none z-0 overflow-hidden">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img
                        src={companySettings?.logoUrl || "/logo.png"}
                        alt="Watermark Logo"
                        className="w-72 sm:w-80 h-72 sm:h-80 object-contain opacity-[0.06] grayscale contrast-125"
                        onError={(e) => {
                          (e.target as any).style.display = "none";
                        }}
                      />
                    </div>

                    {/* Header Bar */}
                    <div className="flex justify-between items-start border-b-2 border-[#1e3a8a] pb-4 mb-5">
                      <div className="flex items-center gap-3">
                        <div className="w-14 h-14 rounded border border-slate-200 p-1 flex items-center justify-center flex-shrink-0">
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img
                            src={companySettings?.logoUrl || "/logo.png"}
                            alt="Logo"
                            className="max-h-full max-w-full object-contain"
                            onError={(e) => {
                              (e.target as any).style.display = "none";
                            }}
                          />
                        </div>
                        <div>
                          <h2 className="text-lg font-bold text-[#1e3a8a] uppercase tracking-wide">
                            {companySettings?.name || "B.K. ENGINEERING WORKS"}
                          </h2>
                          <p className="text-3xs font-bold text-slate-700 uppercase tracking-wider">
                            INDUSTRIAL ERECTION, PIPING & STRUCTURAL FABRICATION
                          </p>
                          <p className="text-3xs text-slate-500 mt-0.5 max-w-sm">
                            {companySettings?.address ||
                              "Plot No. 42, Industrial Area, Phase-II, Bangalore, Karnataka - 560058"}
                          </p>
                        </div>
                      </div>
                      <div className="text-right text-3xs text-slate-600 space-y-0.5">
                        {companySettings?.phone && <p>Phone: {companySettings.phone}</p>}
                        {companySettings?.email && <p>Email: {companySettings.email}</p>}
                        <div className="bg-slate-100 border border-slate-200 px-2 py-0.5 rounded text-3xs font-bold text-slate-800 inline-block mt-1">
                          GSTIN: {companySettings?.gstin || "29AABCB1234F1Z8"}
                        </div>
                      </div>
                    </div>

                    {/* Reference Line */}
                    <div className="flex justify-between items-center pb-2 mb-6 border-b border-slate-200 text-xs">
                      <span className="font-bold text-[#1e3a8a]">
                        Ref No: {previewCert.certificateNo || "BK/2026/0001"}
                      </span>
                      <span className="text-slate-600">
                        Date: {formatDateDisplay(previewCert.issuedDate)}
                      </span>
                    </div>

                    {/* Letterhead Title */}
                    <div className="text-center my-6">
                      <h1 className="text-lg font-bold tracking-widest uppercase text-[#1e3a8a] border-b-2 border-amber-600 inline-block pb-1">
                        Experience & Service Certificate
                      </h1>
                      <p className="text-2xs font-bold tracking-wider text-slate-500 uppercase mt-2">
                        TO WHOMSOEVER IT MAY CONCERN
                      </p>
                    </div>

                    {/* Body */}
                    <div className="space-y-4 text-xs sm:text-sm text-slate-800 leading-relaxed text-justify my-6">
                      <p>
                        This is to certify that{" "}
                        <strong className="font-bold text-slate-900">
                          Mr./Ms. {previewCert.employeeName}
                        </strong>
                        {previewCert.fatherName && ` S/o Shri ${previewCert.fatherName}`}
                        {previewCert.employeeCode && ` (Employee ID: ${previewCert.employeeCode})`}{" "}
                        was an esteemed employee of{" "}
                        <strong className="font-bold text-[#1e3a8a]">
                          {companySettings?.name || "B.K. ENGINEERING WORKS"}
                        </strong>
                        , designated as{" "}
                        <strong className="font-bold text-slate-900">{previewCert.designation}</strong>
                        {previewCert.department && ` in the ${previewCert.department} department`}.
                      </p>

                      <p>
                        They served with our organization for the tenure from{" "}
                        <strong className="font-bold text-slate-900">
                          {formatDateDisplay(previewCert.joiningDate)}
                        </strong>{" "}
                        to{" "}
                        <strong className="font-bold text-slate-900">
                          {previewCert.isCurrentlyWorking
                            ? "Present (Currently Employed)"
                            : formatDateDisplay(previewCert.relievingDate)}
                        </strong>
                        {previewCert.workDuration && (
                          <span> (Total Service Tenure: <strong>{previewCert.workDuration}</strong>)</span>
                        )}
                        .
                      </p>

                      {/* Structured details box */}
                      <div className="bg-slate-50 border border-slate-200 rounded-md p-3.5 my-4">
                        <div className="grid grid-cols-2 gap-3 text-2xs">
                          <div>
                            <span className="text-slate-500 uppercase font-bold block text-3xs">Employee Name</span>
                            <span className="font-bold text-slate-900">{previewCert.employeeName}</span>
                          </div>
                          <div>
                            <span className="text-slate-500 uppercase font-bold block text-3xs">Designation / Post</span>
                            <span className="font-bold text-[#1e3a8a]">{previewCert.designation}</span>
                          </div>
                          <div>
                            <span className="text-slate-500 uppercase font-bold block text-3xs">Department</span>
                            <span className="font-bold text-slate-900">{previewCert.department || "Operations"}</span>
                          </div>
                          <div>
                            <span className="text-slate-500 uppercase font-bold block text-3xs">Tenure Duration</span>
                            <span className="font-bold text-emerald-800">{previewCert.workDuration || "Completed"}</span>
                          </div>
                        </div>
                      </div>

                      <p>
                        {previewCert.conductRemark ||
                          "During their tenure with us, they demonstrated exceptional commitment, strong technical capabilities, reliability, and high moral character. Their conduct and dedication toward work were found to be very good."}
                      </p>

                      <p>
                        We have no objection to them seeking employment elsewhere, and we wish them continued success and bright accomplishments in all their future professional endeavors.
                      </p>
                    </div>

                    {/* Footer */}
                    <div className="flex justify-between items-end border-t border-slate-200 pt-6 mt-8">
                      {/* Left: QR Code Verification */}
                      <div className="flex items-center gap-2.5">
                        <div className="p-1 bg-white border border-slate-300 rounded shadow-2xs">
                          {previewQrUrl ? (
                            // eslint-disable-next-line @next/next/no-img-element
                            <img
                              src={previewQrUrl}
                              alt="QR Verification"
                              className="w-14 h-14 object-contain"
                            />
                          ) : (
                            <div className="w-14 h-14 bg-slate-100 flex items-center justify-center text-3xs text-slate-400">
                              QR
                            </div>
                          )}
                        </div>
                        <div className="space-y-0.5 text-3xs text-slate-500">
                          <p className="font-bold text-[#1e3a8a] uppercase text-2xs">Scan to Verify</p>
                          <p>Ref: {previewCert.certificateNo || "BK/2026/0001"}</p>
                          <p>Official corporate issuance</p>
                        </div>
                      </div>

                      {/* Center: Corporate Seal if available */}
                      {companySettings?.sealUrl && (
                        // eslint-disable-next-line @next/next/no-img-element
                        <img
                          src={companySettings.sealUrl}
                          alt="Seal"
                          className="w-16 h-16 object-contain opacity-80"
                        />
                      )}

                      {/* Right: Signature */}
                      <div className="text-center min-w-[170px]">
                        {companySettings?.signatureUrl ? (
                          // eslint-disable-next-line @next/next/no-img-element
                          <img
                            src={companySettings.signatureUrl}
                            alt="Signature"
                            className="h-10 mx-auto object-contain mb-1"
                          />
                        ) : (
                          <div className="h-8" />
                        )}
                        <div className="w-40 h-px bg-slate-400 mx-auto mb-1"></div>
                        <p className="text-3xs font-bold uppercase text-[#1e3a8a]">
                          For {companySettings?.name || "B.K. Engineering Works"}
                        </p>
                        <p className="text-xs font-bold text-slate-900">{previewCert.signatoryName || "Birendra Kumar Singh"}</p>
                        <p className="text-3xs uppercase text-slate-600">
                          {previewCert.signatoryDesignation || "Authorised Signatory"}
                        </p>
                      </div>
                    </div>
                  </div>
                )}
              </div>
            </div>
          </div>
        )}
      </div>
    </Navigation>
  );
}

export default function ExperienceCertificatesPage() {
  return (
    <React.Suspense
      fallback={
        <Navigation>
          <div className="flex items-center justify-center py-40">
            <Loader2 className="animate-spin text-primary" size={36} />
          </div>
        </Navigation>
      }
    >
      <CertificatesContent />
    </React.Suspense>
  );
}

