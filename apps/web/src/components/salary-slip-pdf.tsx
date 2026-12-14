import * as React from "react";
import { Document, Page, Text, View, StyleSheet, Image, Font } from "@react-pdf/renderer";
import { convertNumberToIndianWords, formatEmployeeId } from "shared";

// Register custom fonts (Inter) matching invoice PDF
Font.register({
  family: "Inter",
  fonts: [
    { src: "/fonts/Inter-Regular.ttf", fontWeight: "normal" },
    { src: "/fonts/Inter-Bold.ttf", fontWeight: "bold" },
  ],
});

const styles = StyleSheet.create({
  page: {
    fontFamily: "Inter",
    fontSize: 9,
    padding: 40,
    color: "#1e293b",
    lineHeight: 1.4,
  },
  header: {
    flexDirection: "row",
    justifyContent: "space-between",
    borderTopWidth: 3,
    borderTopColor: "#1e3a8a",
    borderBottomWidth: 1,
    borderBottomColor: "#e2e8f0",
    paddingTop: 12,
    paddingBottom: 15,
    marginBottom: 20,
  },
  logoContainer: {
    flexDirection: "row",
    alignItems: "center",
    width: "62%",
  },
  logo: {
    width: 46,
    height: 46,
    borderRadius: 4,
    marginRight: 10,
  },
  companyName: {
    fontSize: 13,
    fontWeight: "bold",
    color: "#0f172a",
    letterSpacing: -0.3,
  },
  companySub: {
    fontSize: 5.6,
    color: "#475569",
    letterSpacing: 0.5,
    marginTop: 7,
    textTransform: "uppercase",
    fontWeight: "bold",
  },
  companyDetails: {
    alignItems: "flex-end",
    width: "36%",
  },
  companyDetailText: {
    fontSize: 7.5,
    color: "#475569",
    lineHeight: 1.35,
  },
  title: {
    fontSize: 18,
    fontWeight: "bold",
    color: "#1e3a8a",
    letterSpacing: 2,
    marginBottom: 9,
    textTransform: "uppercase",
  },
  infoSection: {
    flexDirection: "row",
    justifyContent: "space-between",
    marginBottom: 20,
    padding: 10,
    backgroundColor: "#f8fafc",
    borderRadius: 6,
    borderWidth: 1,
    borderColor: "#f1f5f9",
  },
  metaLeft: {
    width: "50%",
  },
  metaRight: {
    width: "45%",
    alignItems: "flex-end",
  },
  sectionTitle: {
    fontSize: 7,
    fontWeight: "bold",
    color: "#64748b",
    textTransform: "uppercase",
    marginBottom: 6,
    letterSpacing: 1,
  },
  boldText: {
    fontWeight: "bold",
    color: "#0f172a",
  },
  metaGrid: {
    flexDirection: "row",
    justifyContent: "flex-end",
    marginBottom: 3,
  },
  metaLabel: {
    color: "#64748b",
    marginRight: 6,
    fontSize: 8,
  },
  metaVal: {
    fontFamily: "Courier",
    fontWeight: "bold",
    fontSize: 8,
  },
  tableContainer: {
    flexDirection: "row",
    justifyContent: "space-between",
    marginBottom: 20,
  },
  tableBlock: {
    width: "48%",
    borderWidth: 1,
    borderColor: "#cbd5e1",
    borderRadius: 6,
    overflow: "hidden",
  },
  tableHeader: {
    flexDirection: "row",
    backgroundColor: "#f1f5f9",
    borderBottomWidth: 1,
    borderBottomColor: "#cbd5e1",
    fontWeight: "bold",
    padding: 6,
  },
  tableRow: {
    flexDirection: "row",
    borderBottomWidth: 0.5,
    borderBottomColor: "#cbd5e1",
    padding: 6,
  },
  colDesc: { width: "70%" },
  colAmt: { width: "30%", textAlign: "right" },
  totalRow: {
    flexDirection: "row",
    backgroundColor: "#f8fafc",
    padding: 6,
    fontWeight: "bold",
    borderTopWidth: 1,
    borderTopColor: "#94a3b8",
  },
  netPayContainer: {
    flexDirection: "row",
    justifyContent: "space-between",
    backgroundColor: "#f0f4f8", // Soft light blue highlight
    padding: 12,
    borderRadius: 6,
    borderWidth: 1.5,
    borderColor: "#1E3A8A",
    marginBottom: 20,
  },
  wordsBox: {
    width: "60%",
  },
  netPayBox: {
    width: "35%",
    alignItems: "flex-end",
    justifyContent: "center",
  },
  netPayTitle: {
    fontSize: 8,
    fontWeight: "bold",
    color: "#1E3A8A",
    textTransform: "uppercase",
    marginBottom: 2,
  },
  netPayValue: {
    fontSize: 14,
    fontWeight: "bold",
    color: "#1E3A8A",
  },
  bankContainer: {
    padding: 10,
    backgroundColor: "#f8fafc",
    borderRadius: 6,
    borderWidth: 1,
    borderColor: "#e2e8f0",
    marginBottom: 20,
  },
  bankGrid: {
    flexDirection: "row",
    flexWrap: "wrap",
    marginTop: 4,
  },
  bankItem: {
    width: "45%",
    marginRight: 10,
    marginBottom: 5,
  },
  bankItemText: {
    fontSize: 8,
  },
  footer: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "flex-end",
    marginTop: "auto",
    paddingTop: 15,
    borderTopWidth: 1,
    borderTopColor: "#e2e8f0",
  },
  disclaimer: {
    fontSize: 7,
    color: "#94a3b8",
    textAlign: "center",
    marginTop: 15,
  },
  signBox: {
    width: "40%",
    alignItems: "center",
    position: "relative",
  },
  signatureImg: {
    maxHeight: 35,
    maxWidth: 120,
    objectFit: "contain",
    marginBottom: 5,
  },
  sealImg: {
    position: "absolute",
    right: 20,
    top: -20,
    width: 50,
    height: 50,
    opacity: 0.5,
  },
});

const modernStyles = StyleSheet.create({
  header: {
    flexDirection: "row",
    justifyContent: "space-between",
    backgroundColor: "#f8fafc", // Clean, light off-white printable background
    borderLeftWidth: 4,
    borderLeftColor: "#1e3a8a", // Clean dark blue border accent
    paddingHorizontal: 18,
    paddingVertical: 16,
    borderRadius: 6,
    marginBottom: 20,
  },
  companyName: {
    fontSize: 13,
    fontWeight: "bold",
    color: "#0f172a", // Dark slate for readability
    letterSpacing: -0.3,
  },
  companySub: {
    fontSize: 5.6,
    color: "#1e3a8a", // Dark blue tagline
    letterSpacing: 0.5,
    marginTop: 7,
    textTransform: "uppercase",
    fontWeight: "bold",
  },
  companyDetailText: {
    fontSize: 7.5,
    color: "#475569", // Dark gray detail text
    lineHeight: 1.35,
  },
  title: {
    fontSize: 18,
    fontWeight: "bold",
    color: "#1e3a8a", // Clean dark blue title
    letterSpacing: 2,
    marginBottom: 9,
    textTransform: "uppercase",
  },
});

interface SalarySlipPdfProps {
  slip: any;
  companySettings: any;
  theme?: "classic" | "modern";
}

export const SalarySlipPdfDocument: React.FC<SalarySlipPdfProps> = ({ slip, companySettings, theme = "classic" }) => {
  const isModern = theme === "modern";
  const s = {
    ...styles,
    ...(isModern && {
      header: modernStyles.header,
      companyName: modernStyles.companyName,
      companySub: modernStyles.companySub,
      companyDetailText: modernStyles.companyDetailText,
      title: modernStyles.title,
    })
  };
  const company = companySettings || {
    name: "B.K. Engineering Works",
    gstin: "27AAAAA1111A1Z1",
    pan: "ABCDE1234F",
    address: "Registered Address, Mumbai",
    phone: "",
    email: "",
    logoUrl: "",
    signatureUrl: "",
    sealUrl: "",
  };

  const worker = slip.worker || {
    name: "Worker Name",
    id: formatEmployeeId(new Date(), 1),
    designation: "Welder",
    department: "Fabrication",
    bankName: "",
    bankAccount: "",
    ifsc: "",
  };

  const monthName = new Date(slip.year, slip.month - 1).toLocaleString("en-IN", { month: "long" });

  const earnings = [
    { label: "Basic Salary", amount: Number(slip.basicSalary) },
    { label: "Overtime Wages", amount: Number(slip.overtimeAmount) },
    { label: "Site/Travel Allowance", amount: Number(slip.allowances) },
    { label: "Bonus / Incentives", amount: Number(slip.bonus) },
  ];
  const totalEarnings = earnings.reduce((sum, item) => sum + item.amount, 0);

  const deductions = [
    { label: "PF / ESI Contribution", amount: Number(slip.deductions) > 0 ? Number(slip.deductions) : 0 },
    // Deduction notes detail
    { label: slip.deductionNotes || "Absence / Advance Deductions", amount: Number(slip.deductions) > 0 ? 0 : 0 }, 
  ];
  // Deductions are simple itemized sum
  const totalDeductions = Number(slip.deductions);

  // Amount in words
  const netPayWords = convertNumberToIndianWords(Number(slip.netPay));

  return (
    <Document>
      <Page size="A4" style={styles.page}>
        
        {/* Header Section */}
        <View style={s.header}>
          <View style={[s.logoContainer, { width: "53%" }]}>
            {company.logoUrl ? (
              <Image src={company.logoUrl} style={s.logo} />
            ) : (
              <Image src="/logo.png" style={s.logo} />
            )}
            <View>
              <Text style={s.companyName}>{company.name}</Text>
              <Text style={s.companySub}>INDUSTRIAL ERECTION, PIPING & STRUCTURAL FABRICATION</Text>
            </View>
          </View>
          <View style={[s.companyDetails, { width: "45%", alignItems: "flex-end" }]}>
            <Text style={s.title}>Salary Slip</Text>
            <Text style={[s.companyDetailText, { fontSize: 4.8, textAlign: "right" }]}>{company.address}</Text>
            <View style={{ flexDirection: "row", marginTop: 2 }}>
              {company.phone && <Text style={[s.companyDetailText, { fontSize: 5.0 }]}>Ph: {company.phone}</Text>}
              {company.phone && company.email && <Text style={[s.companyDetailText, { marginHorizontal: 4, color: "#cbd5e1", fontSize: 5.0 }]}>|</Text>}
              {company.email && <Text style={[s.companyDetailText, { fontSize: 5.0 }]}>Email: {company.email}</Text>}
            </View>
            <View style={{ flexDirection: "row", marginTop: 4, backgroundColor: "#f8fafc", paddingHorizontal: 6, paddingVertical: 2, borderRadius: 4, borderWidth: 0.5, borderColor: "#e2e8f0", alignItems: "center" }}>
              <Text style={[s.companyDetailText, { fontWeight: "bold", color: "#0f172a", fontSize: 5.5 }]}>GSTIN: {company.gstin || "URD"}</Text>
              {company.pan && <Text style={[s.companyDetailText, { marginHorizontal: 4, color: "#cbd5e1", fontSize: 5.5 }]}>|</Text>}
              {company.pan && <Text style={[s.companyDetailText, { fontWeight: "bold", color: "#0f172a", fontSize: 5.5 }]}>PAN: {company.pan}</Text>}
            </View>
          </View>
        </View>

        {/* Worker Info & Period */}
        <View style={styles.infoSection}>
          <View style={styles.metaLeft}>
            <Text style={styles.sectionTitle}>Employee Information</Text>
            <Text style={[styles.boldText, { fontSize: 10 }]}>{worker.name}</Text>
            <Text style={{ marginTop: 2 }}>Employee ID: {(worker as any).employeeCode || (worker.id && worker.id.startsWith("BK-EMP-") ? worker.id : formatEmployeeId((worker as any).joiningDate, 1))}</Text>
            <Text>Designation: {worker.designation}</Text>
            <Text>Department: {worker.department || "General"}</Text>
            <Text>Wage Period: {monthName} {slip.year}</Text>
          </View>
          <View style={styles.metaRight}>
            <Text style={styles.sectionTitle}>Payroll Specs</Text>
            <View style={styles.metaGrid}>
              <Text style={styles.metaLabel}>Slip No:</Text>
              <Text style={[styles.metaVal, styles.boldText]}>{slip.slipNumber || "DRAFT"}</Text>
            </View>
            <View style={styles.metaGrid}>
              <Text style={styles.metaLabel}>Days Present:</Text>
              <Text style={styles.metaVal}>{Number(slip.daysPresent)}</Text>
            </View>
            <View style={styles.metaGrid}>
              <Text style={styles.metaLabel}>Days Absent:</Text>
              <Text style={styles.metaVal}>{Number(slip.daysAbsent)}</Text>
            </View>
            {Number(slip.overtimeHours) > 0 && (
              <View style={styles.metaGrid}>
                <Text style={styles.metaLabel}>Overtime Hours:</Text>
                <Text style={styles.metaVal}>{Number(slip.overtimeHours)} hrs</Text>
              </View>
            )}
          </View>
        </View>

        {/* Earnings & Deductions Tables */}
        <View style={styles.tableContainer}>
          
          {/* Earnings Block */}
          <View style={styles.tableBlock}>
            <View style={styles.tableHeader}>
              <Text style={styles.colDesc}>Earnings (Inclusions)</Text>
              <Text style={styles.colAmt}>Amount</Text>
            </View>
            {earnings.map((e, idx) => (
              <View key={idx} style={styles.tableRow}>
                <Text style={styles.colDesc}>{e.label}</Text>
                <Text style={styles.colAmt}>₹{e.amount.toFixed(2)}</Text>
              </View>
            ))}
            <View style={styles.totalRow}>
              <Text style={styles.colDesc}>Gross Earnings</Text>
              <Text style={styles.colAmt}>₹{totalEarnings.toFixed(2)}</Text>
            </View>
          </View>

          {/* Deductions Block */}
          <View style={styles.tableBlock}>
            <View style={styles.tableHeader}>
              <Text style={styles.colDesc}>Deductions (Exclusions)</Text>
              <Text style={styles.colAmt}>Amount</Text>
            </View>
            <View style={styles.tableRow}>
              <Text style={styles.colDesc}>Total Deductions</Text>
              <Text style={styles.colAmt}>₹{totalDeductions.toFixed(2)}</Text>
            </View>
            {slip.deductionNotes ? (
              <View style={[styles.tableRow, { borderBottomWidth: 0 }]}>
                <Text style={[styles.colDesc, { fontSize: 7, color: "#64748b" }]}>Reason: {slip.deductionNotes}</Text>
                <Text style={styles.colAmt}></Text>
              </View>
            ) : (
              <View style={[styles.tableRow, { borderBottomWidth: 0, height: 40 }]}>
                <Text style={styles.colDesc}></Text>
                <Text style={styles.colAmt}></Text>
              </View>
            )}
            <View style={styles.totalRow}>
              <Text style={styles.colDesc}>Gross Deductions</Text>
              <Text style={styles.colAmt}>₹{totalDeductions.toFixed(2)}</Text>
            </View>
          </View>

        </View>

        {/* Net Pay summary block (words + figure) */}
        <View style={styles.netPayContainer}>
          <View style={styles.wordsBox}>
            <Text style={styles.sectionTitle}>Net Payable Amount (In Words)</Text>
            <Text style={[styles.boldText, { fontSize: 8.5 }]}>{netPayWords}</Text>
          </View>
          <View style={styles.netPayBox}>
            <Text style={styles.netPayTitle}>Net Take-Home Pay</Text>
            <Text style={styles.netPayValue}>₹{Number(slip.netPay).toLocaleString("en-IN", { minimumFractionDigits: 2 })}</Text>
          </View>
        </View>

        {/* Payment mode / bank transfer details used */}
        <View style={styles.bankContainer}>
          <Text style={styles.sectionTitle}>Employee Bank Settlement details</Text>
          <View style={styles.bankGrid}>
            <View style={styles.bankItem}>
              <Text style={styles.bankItemText}><Text style={{ color: "#64748b" }}>Bank Name: </Text>{worker.bankName || "—"}</Text>
              <Text style={styles.bankItemText}><Text style={{ color: "#64748b" }}>Account No: </Text>{worker.bankAccount || "—"}</Text>
            </View>
            <View style={styles.bankItem}>
              <Text style={styles.bankItemText}><Text style={{ color: "#64748b" }}>IFSC Code: </Text>{worker.ifsc || "—"}</Text>
              <Text style={styles.bankItemText}><Text style={{ color: "#64748b" }}>Payment Mode: </Text>{slip.paymentMode || "Pending"}</Text>
            </View>
          </View>
        </View>

        {/* Signatures & Seal Footer */}
        <View style={styles.footer}>
          <View style={{ width: "50%" }}>
            <Text style={styles.sectionTitle}>Remarks / Notes</Text>
            <Text style={{ fontSize: 7, color: "#64748b" }}>
              1. Salary is credited by the 7th of every month.
              {"\n"}2. Please verify the days present and overtime logs in case of discrepancies.
            </Text>
          </View>
          <View style={styles.signBox}>
            {company.sealUrl && (
              <Image src={company.sealUrl} style={styles.sealImg} />
            )}
            <Text style={[styles.sectionTitle, { marginBottom: 15 }]}>For {company.name}</Text>
            {company.signatureUrl ? (
              <Image src={company.signatureUrl} style={styles.signatureImg} />
            ) : (
              <View style={{ height: 35 }} />
            )}
            <Text style={{ fontSize: 8, borderTopWidth: 0.5, borderTopColor: "#94a3b8", width: "100%", textAlign: "center", paddingTop: 3 }}>
              Authorized Signatory
            </Text>
          </View>
        </View>

        <Text style={styles.disclaimer}>
          This is a computer generated document and does not require a physical signature.
        </Text>

      </Page>
    </Document>
  );
};
