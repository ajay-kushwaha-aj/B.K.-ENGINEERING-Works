import * as React from "react";
import { Document, Page, Text, View, StyleSheet, Image, Font } from "@react-pdf/renderer";

// Register custom fonts (Inter) if available
try {
  Font.register({
    family: "Inter",
    fonts: [
      { src: "/fonts/Inter-Regular.ttf", fontWeight: "normal" },
      { src: "/fonts/Inter-Bold.ttf", fontWeight: "bold" },
    ],
  });
} catch (e) {
  // Font registration fallback
}

export interface ExperienceCertificatePdfProps {
  cert: {
    certificateNo: string;
    employeeName: string;
    fatherName?: string | null;
    employeeCode?: string | null;
    designation: string;
    department?: string | null;
    joiningDate: string | Date;
    relievingDate?: string | Date | null;
    isCurrentlyWorking?: boolean;
    workDuration?: string | null;
    conductRemark?: string | null;
    issuedDate?: string | Date;
    signatoryName?: string;
    signatoryDesignation?: string;
    notes?: string | null;
    worker?: {
      name?: string;
      phone?: string;
      aadharNumber?: string | null;
      panNumber?: string | null;
    } | null;
  };
  companySettings?: {
    name?: string;
    tagline?: string | null;
    gstin?: string | null;
    pan?: string | null;
    address?: string | null;
    phone?: string | null;
    email?: string | null;
    website?: string | null;
    logoUrl?: string | null;
    signatureUrl?: string | null;
    sealUrl?: string | null;
    state?: string;
  } | null;
  layout?: "landscape" | "portrait";
  qrDataUrl?: string | null;
}

function formatDate(d: string | Date | null | undefined): string {
  if (!d) return "";
  const dateObj = new Date(d);
  if (isNaN(dateObj.getTime())) return String(d);
  return dateObj.toLocaleDateString("en-IN", {
    day: "2-digit",
    month: "long",
    year: "numeric",
  });
}

// ─── STYLES FOR LANDSCAPE CERTIFICATE (Standard Certificate Size: A4 Landscape) ───
const landscapeStyles = StyleSheet.create({
  page: {
    padding: 24,
    backgroundColor: "#ffffff",
    fontFamily: "Helvetica",
    color: "#0f172a",
    position: "relative",
  },
  outerBorder: {
    borderWidth: 3,
    borderColor: "#1e3a8a", // Navy
    borderRadius: 8,
    padding: 5,
    height: "100%",
  },
  innerBorder: {
    borderWidth: 1.5,
    borderColor: "#b45309", // Warm Gold / Amber Accent
    borderRadius: 6,
    padding: 16,
    height: "100%",
    backgroundColor: "#ffffff",
    display: "flex",
    flexDirection: "column",
    justifyContent: "space-between",
    position: "relative",
  },
  watermark: {
    position: "absolute",
    top: 155,
    left: 270,
    width: 250,
    height: 250,
    opacity: 0.06,
  },
  topBar: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
    borderBottomWidth: 1,
    borderBottomColor: "#e2e8f0",
    paddingBottom: 10,
    marginBottom: 8,
  },
  logoAndCompany: {
    flexDirection: "row",
    alignItems: "center",
    maxWidth: "68%",
  },
  logoImg: {
    width: 48,
    height: 48,
    marginRight: 12,
    borderRadius: 4,
  },
  companyName: {
    fontSize: 16,
    fontWeight: "bold",
    color: "#1e3a8a",
    letterSpacing: 0.5,
    textTransform: "uppercase",
  },
  companyTagline: {
    fontSize: 7.5,
    color: "#475569",
    marginTop: 2,
    fontWeight: "bold",
    letterSpacing: 0.5,
    textTransform: "uppercase",
  },
  companyMeta: {
    fontSize: 6.8,
    color: "#64748b",
    marginTop: 3,
    lineHeight: 1.3,
  },
  refBadgeContainer: {
    alignItems: "flex-end",
    maxWidth: "32%",
  },
  serialBadge: {
    backgroundColor: "#f8fafc",
    borderWidth: 1,
    borderColor: "#cbd5e1",
    paddingHorizontal: 8,
    paddingVertical: 4,
    borderRadius: 4,
    alignItems: "flex-end",
  },
  serialLabel: {
    fontSize: 6.5,
    color: "#64748b",
    textTransform: "uppercase",
    letterSpacing: 0.5,
  },
  serialNumber: {
    fontSize: 9,
    fontWeight: "bold",
    color: "#1e3a8a",
    marginTop: 1,
    letterSpacing: 0.5,
  },
  issueDateText: {
    fontSize: 7.5,
    color: "#475569",
    marginTop: 4,
  },
  titleContainer: {
    alignItems: "center",
    marginVertical: 6,
  },
  mainTitle: {
    fontSize: 18,
    fontWeight: "bold",
    color: "#1e3a8a",
    letterSpacing: 2,
    textTransform: "uppercase",
  },
  subTitleDecoration: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    marginTop: 3,
  },
  lineDecor: {
    width: 60,
    height: 1.5,
    backgroundColor: "#b45309",
  },
  starDecor: {
    marginHorizontal: 8,
    fontSize: 8,
    color: "#b45309",
    fontWeight: "bold",
  },
  whomsoever: {
    fontSize: 8.5,
    fontWeight: "bold",
    color: "#475569",
    letterSpacing: 1.5,
    textTransform: "uppercase",
    marginTop: 4,
  },
  bodyContent: {
    marginVertical: 4,
    paddingHorizontal: 12,
  },
  bodyParagraph: {
    fontSize: 9,
    lineHeight: 1.55,
    color: "#1e293b",
    textAlign: "justify",
    marginBottom: 6,
  },
  empHighlight: {
    fontWeight: "bold",
    color: "#1e3a8a",
  },
  metaTable: {
    flexDirection: "row",
    backgroundColor: "#f8fafc",
    borderWidth: 1,
    borderColor: "#e2e8f0",
    borderRadius: 4,
    marginVertical: 6,
    paddingVertical: 6,
    paddingHorizontal: 10,
    justifyContent: "space-between",
  },
  metaCol: {
    width: "24%",
  },
  metaColLabel: {
    fontSize: 6.5,
    color: "#64748b",
    textTransform: "uppercase",
    fontWeight: "bold",
    marginBottom: 2,
  },
  metaColValue: {
    fontSize: 8.5,
    fontWeight: "bold",
    color: "#0f172a",
  },
  footerSection: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "flex-end",
    borderTopWidth: 1,
    borderTopColor: "#e2e8f0",
    paddingTop: 8,
    marginTop: 4,
  },
  verificationBlock: {
    width: "48%",
  },
  qrContainer: {
    flexDirection: "row",
    alignItems: "center",
  },
  qrImage: {
    width: 48,
    height: 48,
    borderRadius: 3,
    borderWidth: 0.5,
    borderColor: "#cbd5e1",
    marginRight: 8,
  },
  qrMetaBlock: {
    flex: 1,
    flexDirection: "column",
    justifyContent: "center",
  },
  qrTitle: {
    fontSize: 7.5,
    fontWeight: "bold",
    color: "#1e3a8a",
    textTransform: "uppercase",
    letterSpacing: 0.5,
  },
  qrSubtitle: {
    fontSize: 6.2,
    color: "#64748b",
    marginTop: 1,
  },
  qrSerial: {
    fontSize: 6.8,
    fontWeight: "bold",
    color: "#b45309",
    marginTop: 1.5,
  },
  verifNotice: {
    fontSize: 6.2,
    color: "#64748b",
    lineHeight: 1.3,
  },
  officialStampSeal: {
    width: 52,
    height: 52,
    position: "absolute",
    right: 140,
    bottom: -5,
    opacity: 0.85,
  },
  signatoryBlock: {
    width: "40%",
    alignItems: "center",
  },
  signatureImg: {
    height: 38,
    maxWidth: 130,
    objectFit: "contain",
    marginBottom: 3,
  },
  signLine: {
    width: 140,
    height: 1,
    backgroundColor: "#94a3b8",
    marginBottom: 4,
  },
  signatoryOrg: {
    fontSize: 7.5,
    fontWeight: "bold",
    color: "#1e3a8a",
    textTransform: "uppercase",
  },
  signatoryName: {
    fontSize: 8.5,
    fontWeight: "bold",
    color: "#0f172a",
    marginTop: 1,
  },
  signatoryRole: {
    fontSize: 7,
    color: "#475569",
    textTransform: "uppercase",
    letterSpacing: 0.5,
  },
});

// ─── STYLES FOR PORTRAIT CERTIFICATE (Standard A4 Letterhead Format) ───
const portraitStyles = StyleSheet.create({
  page: {
    padding: 36,
    backgroundColor: "#ffffff",
    fontFamily: "Helvetica",
    color: "#0f172a",
    fontSize: 9.5,
    lineHeight: 1.5,
    display: "flex",
    flexDirection: "column",
    justifyContent: "space-between",
    position: "relative",
  },
  watermark: {
    position: "absolute",
    top: 275,
    left: 145,
    width: 240,
    height: 240,
    opacity: 0.06,
  },
  header: {
    borderBottomWidth: 2,
    borderBottomColor: "#1e3a8a",
    paddingBottom: 12,
    marginBottom: 16,
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
  },
  logoAndCompany: {
    flexDirection: "row",
    alignItems: "center",
    maxWidth: "65%",
  },
  logoImg: {
    width: 50,
    height: 50,
    marginRight: 12,
    borderRadius: 4,
  },
  companyName: {
    fontSize: 15,
    fontWeight: "bold",
    color: "#1e3a8a",
    letterSpacing: 0.5,
    textTransform: "uppercase",
  },
  companyTagline: {
    fontSize: 7.5,
    color: "#475569",
    marginTop: 2,
    fontWeight: "bold",
    letterSpacing: 0.5,
    textTransform: "uppercase",
  },
  companyMeta: {
    fontSize: 7,
    color: "#64748b",
    marginTop: 3,
    lineHeight: 1.3,
  },
  headerRight: {
    alignItems: "flex-end",
    maxWidth: "35%",
  },
  headerRightText: {
    fontSize: 7.5,
    color: "#475569",
    lineHeight: 1.35,
    textAlign: "right",
  },
  badgePill: {
    backgroundColor: "#f1f5f9",
    paddingHorizontal: 6,
    paddingVertical: 2,
    borderRadius: 3,
    marginTop: 4,
    borderWidth: 0.5,
    borderColor: "#cbd5e1",
  },
  badgeText: {
    fontSize: 6.5,
    fontWeight: "bold",
    color: "#0f172a",
  },
  refDateRow: {
    flexDirection: "row",
    justifyContent: "space-between",
    marginBottom: 18,
    borderBottomWidth: 0.5,
    borderBottomColor: "#e2e8f0",
    paddingBottom: 8,
  },
  refNumber: {
    fontSize: 8.5,
    fontWeight: "bold",
    color: "#1e3a8a",
  },
  dateText: {
    fontSize: 8.5,
    color: "#475569",
  },
  titleContainer: {
    alignItems: "center",
    marginVertical: 14,
  },
  title: {
    fontSize: 16,
    fontWeight: "bold",
    color: "#1e3a8a",
    letterSpacing: 1.5,
    textTransform: "uppercase",
    borderBottomWidth: 1.5,
    borderBottomColor: "#b45309",
    paddingBottom: 4,
    marginBottom: 6,
  },
  whomsoever: {
    fontSize: 9,
    fontWeight: "bold",
    color: "#475569",
    letterSpacing: 1,
    textTransform: "uppercase",
  },
  body: {
    marginVertical: 8,
  },
  paragraph: {
    fontSize: 9.5,
    lineHeight: 1.7,
    color: "#1e293b",
    textAlign: "justify",
    marginBottom: 12,
  },
  bold: {
    fontWeight: "bold",
    color: "#0f172a",
  },
  detailsBox: {
    backgroundColor: "#f8fafc",
    borderWidth: 1,
    borderColor: "#e2e8f0",
    borderRadius: 6,
    padding: 10,
    marginVertical: 10,
  },
  detailsGrid: {
    flexDirection: "row",
    flexWrap: "wrap",
    justifyContent: "space-between",
  },
  detailsItem: {
    width: "48%",
    marginBottom: 6,
  },
  detailsLabel: {
    fontSize: 7,
    color: "#64748b",
    textTransform: "uppercase",
    fontWeight: "bold",
  },
  detailsVal: {
    fontSize: 8.5,
    fontWeight: "bold",
    color: "#0f172a",
    marginTop: 1,
  },
  footer: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "flex-end",
    marginTop: 24,
    paddingTop: 12,
    borderTopWidth: 1,
    borderTopColor: "#e2e8f0",
  },
  signBlock: {
    alignItems: "center",
    width: "42%",
  },
  signatureImg: {
    height: 40,
    maxWidth: 130,
    objectFit: "contain",
    marginBottom: 4,
  },
  signLine: {
    width: 140,
    height: 1,
    backgroundColor: "#94a3b8",
    marginBottom: 4,
  },
  sealImg: {
    width: 55,
    height: 55,
    position: "absolute",
    left: 20,
    bottom: 0,
    opacity: 0.8,
  },
  forCompanyText: {
    fontSize: 8,
    fontWeight: "bold",
    color: "#1e3a8a",
    textTransform: "uppercase",
  },
  signName: {
    fontSize: 9,
    fontWeight: "bold",
    color: "#0f172a",
    marginTop: 2,
  },
  signTitle: {
    fontSize: 7.5,
    color: "#475569",
    textTransform: "uppercase",
  },
});

export const ExperienceCertificatePdfDocument: React.FC<ExperienceCertificatePdfProps> = ({
  cert,
  companySettings,
  layout = "landscape",
  qrDataUrl,
}) => {
  const company = {
    name: companySettings?.name || "B.K. ENGINEERING WORKS",
    tagline: companySettings?.tagline || "INDUSTRIAL ERECTION, PIPING & STRUCTURAL FABRICATION",
    address:
      companySettings?.address ||
      "Plot No. 42, Industrial Area, Phase-II, Bangalore, Karnataka - 560058",
    phone: companySettings?.phone || "+91 98765 43210",
    email: companySettings?.email || "info@bkengineeringworks.com",
    website: companySettings?.website || "www.bkengineeringworks.com",
    gstin: companySettings?.gstin || "29AABCB1234F1Z8",
    pan: companySettings?.pan || "AABCB1234F",
    logoUrl: companySettings?.logoUrl || "/logo.png",
    signatureUrl: companySettings?.signatureUrl || null,
    sealUrl: companySettings?.sealUrl || null,
  };

  const joiningFormatted = formatDate(cert.joiningDate);
  const relievingFormatted = cert.isCurrentlyWorking
    ? "Present (Currently Employed)"
    : cert.relievingDate
    ? formatDate(cert.relievingDate)
    : "Present";

  const issuedFormatted = formatDate(cert.issuedDate || new Date());

  // Compose employee title / care-of text
  const fatherPrefix = cert.fatherName ? ` S/o Shri ${cert.fatherName}` : "";
  const empCodeText = cert.employeeCode ? ` (Employee ID: ${cert.employeeCode})` : "";
  const deptText = cert.department ? ` in the ${cert.department} Department` : "";
  const durationText = cert.workDuration ? ` (${cert.workDuration})` : "";

  if (layout === "landscape") {
    return (
      <Document
        title={`Experience Certificate - ${cert.employeeName}`}
        author={company.name}
        subject="Professional Working Experience Certificate"
        keywords="Experience Certificate, Relieving, Employment Verification, Service Certificate"
      >
        <Page size="A4" orientation="landscape" style={landscapeStyles.page}>
          <View style={landscapeStyles.outerBorder}>
            <View style={landscapeStyles.innerBorder}>
              {/* Faded Background Logo Watermark */}
              {company.logoUrl ? (
                <Image src={company.logoUrl} style={landscapeStyles.watermark} />
              ) : null}

              {/* Header */}
              <View style={landscapeStyles.topBar}>
                <View style={landscapeStyles.logoAndCompany}>
                  {company.logoUrl ? (
                    <Image src={company.logoUrl} style={landscapeStyles.logoImg} />
                  ) : null}
                  <View>
                    <Text style={landscapeStyles.companyName}>{company.name}</Text>
                    <Text style={landscapeStyles.companyTagline}>{company.tagline}</Text>
                    <Text style={landscapeStyles.companyMeta}>
                      {company.address}
                      {company.phone ? ` | Phone: ${company.phone}` : ""}
                      {company.email ? ` | Email: ${company.email}` : ""}
                    </Text>
                    <Text style={[landscapeStyles.companyMeta, { fontWeight: "bold", color: "#334155" }]}>
                      GSTIN: {company.gstin} | PAN: {company.pan}
                    </Text>
                  </View>
                </View>

                <View style={landscapeStyles.refBadgeContainer}>
                  <View style={landscapeStyles.serialBadge}>
                    <Text style={landscapeStyles.serialLabel}>Certificate Serial No.</Text>
                    <Text style={landscapeStyles.serialNumber}>{cert.certificateNo || "BK/2026/0001"}</Text>
                  </View>
                  <Text style={landscapeStyles.issueDateText}>Date of Issue: {issuedFormatted}</Text>
                </View>
              </View>

              {/* Certificate Title */}
              <View style={landscapeStyles.titleContainer}>
                <Text style={landscapeStyles.mainTitle}>Certificate of Experience</Text>
                <View style={landscapeStyles.subTitleDecoration}>
                  <View style={landscapeStyles.lineDecor} />
                  <Text style={landscapeStyles.starDecor}>★ ★ ★</Text>
                  <View style={landscapeStyles.lineDecor} />
                </View>
                <Text style={landscapeStyles.whomsoever}>TO WHOMSOEVER IT MAY CONCERN</Text>
              </View>

              {/* Main Certificate Statement */}
              <View style={landscapeStyles.bodyContent}>
                <Text style={landscapeStyles.bodyParagraph}>
                  This is to solemnly certify that{" "}
                  <Text style={landscapeStyles.empHighlight}>
                    Mr./Ms. {cert.employeeName.toUpperCase()}
                  </Text>
                  {fatherPrefix}
                  {empCodeText} has been bonafide employed with our organization,{" "}
                  <Text style={{ fontWeight: "bold" }}>{company.name}</Text>, serving in the capacity of{" "}
                  <Text style={landscapeStyles.empHighlight}>{cert.designation}</Text>
                  {deptText}.
                </Text>

                <Text style={landscapeStyles.bodyParagraph}>
                  The tenure of their professional service commenced from{" "}
                  <Text style={{ fontWeight: "bold" }}>{joiningFormatted}</Text> and concluded on{" "}
                  <Text style={{ fontWeight: "bold" }}>{relievingFormatted}</Text>
                  {durationText}.
                </Text>

                {/* Key specs highlight ribbon */}
                <View style={landscapeStyles.metaTable}>
                  <View style={landscapeStyles.metaCol}>
                    <Text style={landscapeStyles.metaColLabel}>Employee Name</Text>
                    <Text style={landscapeStyles.metaColValue}>{cert.employeeName}</Text>
                  </View>
                  <View style={landscapeStyles.metaCol}>
                    <Text style={landscapeStyles.metaColLabel}>Designation / Post</Text>
                    <Text style={landscapeStyles.metaColValue}>{cert.designation}</Text>
                  </View>
                  <View style={landscapeStyles.metaCol}>
                    <Text style={landscapeStyles.metaColLabel}>Department</Text>
                    <Text style={landscapeStyles.metaColValue}>{cert.department || "Engineering / Operations"}</Text>
                  </View>
                  <View style={landscapeStyles.metaCol}>
                    <Text style={landscapeStyles.metaColLabel}>Total Service Tenure</Text>
                    <Text style={landscapeStyles.metaColValue}>{cert.workDuration || "Full-time Service"}</Text>
                  </View>
                </View>

                <Text style={landscapeStyles.bodyParagraph}>
                  {cert.conductRemark ||
                    "During the tenure of employment, they were found to be exceptionally hardworking, diligent, technically proficient, and maintained an exemplary record of moral conduct, integrity, and discipline."}
                </Text>

                <Text style={landscapeStyles.bodyParagraph}>
                  We extend our warmest appreciation for their valuable contributions and wish them the very best in all their future personal and professional endeavors.
                </Text>
              </View>

              {/* Footer with Authorised Signatory, Seal & Verification */}
              <View style={landscapeStyles.footerSection}>
                <View style={landscapeStyles.verificationBlock}>
                  <View style={landscapeStyles.qrContainer}>
                    {qrDataUrl ? (
                      <Image src={qrDataUrl} style={landscapeStyles.qrImage} />
                    ) : null}
                    <View style={landscapeStyles.qrMetaBlock}>
                      <Text style={landscapeStyles.qrTitle}>Official Authenticity Verified</Text>
                      <Text style={landscapeStyles.qrSubtitle}>Scan QR code to verify certificate authenticity</Text>
                      <Text style={landscapeStyles.qrSerial}>Ref: {cert.certificateNo || "BK/2026/0001"}</Text>
                      <Text style={[landscapeStyles.verifNotice, { marginTop: 2 }]}>
                        Issued under corporate seal of {company.name}
                      </Text>
                    </View>
                  </View>
                </View>

                {/* Stamp / Seal Image if present */}
                {company.sealUrl ? (
                  <Image src={company.sealUrl} style={landscapeStyles.officialStampSeal} />
                ) : null}

                <View style={landscapeStyles.signatoryBlock}>
                  {company.signatureUrl ? (
                    <Image src={company.signatureUrl} style={landscapeStyles.signatureImg} />
                  ) : (
                    <View style={{ height: 28 }} />
                  )}
                  <View style={landscapeStyles.signLine} />
                  <Text style={landscapeStyles.signatoryOrg}>For {company.name}</Text>
                  <Text style={landscapeStyles.signatoryName}>
                    {cert.signatoryName || "Birendra Kumar Singh"}
                  </Text>
                  <Text style={landscapeStyles.signatoryRole}>
                    {cert.signatoryDesignation || "Authorised Signatory"}
                  </Text>
                </View>
              </View>
            </View>
          </View>
        </Page>
      </Document>
    );
  }

  // Portrait Layout
  return (
    <Document
      title={`Experience Certificate - ${cert.employeeName}`}
      author={company.name}
      subject="Professional Working Experience Certificate"
    >
      <Page size="A4" orientation="portrait" style={portraitStyles.page}>
        {/* Faded Background Logo Watermark */}
        {company.logoUrl ? (
          <Image src={company.logoUrl} style={portraitStyles.watermark} />
        ) : null}

        <View>
          {/* Header */}
          <View style={portraitStyles.header}>
            <View style={portraitStyles.logoAndCompany}>
              {company.logoUrl ? (
                <Image src={company.logoUrl} style={portraitStyles.logoImg} />
              ) : null}
              <View>
                <Text style={portraitStyles.companyName}>{company.name}</Text>
                <Text style={portraitStyles.companyTagline}>{company.tagline}</Text>
                <Text style={portraitStyles.companyMeta}>{company.address}</Text>
              </View>
            </View>

            <View style={portraitStyles.headerRight}>
              {company.phone ? <Text style={portraitStyles.headerRightText}>Phone: {company.phone}</Text> : null}
              {company.email ? <Text style={portraitStyles.headerRightText}>Email: {company.email}</Text> : null}
              <View style={portraitStyles.badgePill}>
                <Text style={portraitStyles.badgeText}>GSTIN: {company.gstin}</Text>
              </View>
            </View>
          </View>

          {/* Reference & Date */}
          <View style={portraitStyles.refDateRow}>
            <Text style={portraitStyles.refNumber}>Ref No: {cert.certificateNo || "BK/2026/0001"}</Text>
            <Text style={portraitStyles.dateText}>Date: {issuedFormatted}</Text>
          </View>

          {/* Title */}
          <View style={portraitStyles.titleContainer}>
            <Text style={portraitStyles.title}>EXPERIENCE & SERVICE CERTIFICATE</Text>
            <Text style={portraitStyles.whomsoever}>TO WHOMSOEVER IT MAY CONCERN</Text>
          </View>

          {/* Body */}
          <View style={portraitStyles.body}>
            <Text style={portraitStyles.paragraph}>
              This is to certify that <Text style={portraitStyles.bold}>Mr. / Ms. {cert.employeeName}</Text>
              {fatherPrefix}
              {empCodeText} was an esteemed employee of{" "}
              <Text style={portraitStyles.bold}>{company.name}</Text>, designated as{" "}
              <Text style={portraitStyles.bold}>{cert.designation}</Text>
              {deptText}.
            </Text>

            <Text style={portraitStyles.paragraph}>
              They served with our organization for the tenure from{" "}
              <Text style={portraitStyles.bold}>{joiningFormatted}</Text> to{" "}
              <Text style={portraitStyles.bold}>{relievingFormatted}</Text>
              {durationText}.
            </Text>

            {/* Structured details card */}
            <View style={portraitStyles.detailsBox}>
              <View style={portraitStyles.detailsGrid}>
                <View style={portraitStyles.detailsItem}>
                  <Text style={portraitStyles.detailsLabel}>Employee Full Name</Text>
                  <Text style={portraitStyles.detailsVal}>{cert.employeeName}</Text>
                </View>
                <View style={portraitStyles.detailsItem}>
                  <Text style={portraitStyles.detailsLabel}>Designation / Post</Text>
                  <Text style={portraitStyles.detailsVal}>{cert.designation}</Text>
                </View>
                <View style={portraitStyles.detailsItem}>
                  <Text style={portraitStyles.detailsLabel}>Department</Text>
                  <Text style={portraitStyles.detailsVal}>{cert.department || "Operations & Engineering"}</Text>
                </View>
                <View style={portraitStyles.detailsItem}>
                  <Text style={portraitStyles.detailsLabel}>Employment Duration</Text>
                  <Text style={portraitStyles.detailsVal}>{cert.workDuration || "Completed Tenure"}</Text>
                </View>
                <View style={portraitStyles.detailsItem}>
                  <Text style={portraitStyles.detailsLabel}>Joining Date</Text>
                  <Text style={portraitStyles.detailsVal}>{joiningFormatted}</Text>
                </View>
                <View style={portraitStyles.detailsItem}>
                  <Text style={portraitStyles.detailsLabel}>Relieving / End Date</Text>
                  <Text style={portraitStyles.detailsVal}>{relievingFormatted}</Text>
                </View>
              </View>
            </View>

            <Text style={portraitStyles.paragraph}>
              {cert.conductRemark ||
                "During their tenure with us, they demonstrated exceptional commitment, strong technical capabilities, reliability, and high moral character. Their conduct and dedication toward work were found to be very good."}
            </Text>

            <Text style={portraitStyles.paragraph}>
              We have no objection to them seeking employment elsewhere, and we wish them continued success and bright accomplishments in all their future professional endeavors.
            </Text>
          </View>
        </View>

        {/* Footer */}
        <View style={portraitStyles.footer}>
          <View style={{ width: "50%", flexDirection: "row", alignItems: "center" }}>
            {qrDataUrl ? (
              <Image
                src={qrDataUrl}
                style={{
                  width: 48,
                  height: 48,
                  borderRadius: 3,
                  borderWidth: 0.5,
                  borderColor: "#cbd5e1",
                  marginRight: 8,
                }}
              />
            ) : null}
            <View style={{ flex: 1 }}>
              <Text style={{ fontSize: 7, fontWeight: "bold", color: "#1e3a8a", textTransform: "uppercase" }}>
                Scan to Verify Authenticity
              </Text>
              <Text style={{ fontSize: 6.8, fontWeight: "bold", color: "#b45309", marginTop: 1 }}>
                Ref: {cert.certificateNo || "BK/2026/0001"}
              </Text>
              <Text style={{ fontSize: 6.2, color: "#64748b", marginTop: 1.5, lineHeight: 1.3 }}>
                Registered Office: {company.address}
              </Text>
            </View>
          </View>

          {company.sealUrl ? (
            <Image src={company.sealUrl} style={portraitStyles.sealImg} />
          ) : null}

          <View style={portraitStyles.signBlock}>
            {company.signatureUrl ? (
              <Image src={company.signatureUrl} style={portraitStyles.signatureImg} />
            ) : (
              <View style={{ height: 32 }} />
            )}
            <View style={portraitStyles.signLine} />
            <Text style={portraitStyles.forCompanyText}>For {company.name}</Text>
            <Text style={portraitStyles.signName}>{cert.signatoryName || "Birendra Kumar Singh"}</Text>
            <Text style={portraitStyles.signTitle}>{cert.signatoryDesignation || "Authorised Signatory"}</Text>
          </View>
        </View>
      </Page>
    </Document>
  );
};
