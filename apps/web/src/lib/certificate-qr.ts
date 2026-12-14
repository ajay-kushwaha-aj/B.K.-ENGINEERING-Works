import QRCode from "qrcode";

export interface CertificateQrData {
  certificateNo: string;
  employeeName: string;
  employeeCode?: string | null;
  designation: string;
  department?: string | null;
  joiningDate?: string | Date | null;
  relievingDate?: string | Date | null;
  isCurrentlyWorking?: boolean;
  workDuration?: string | null;
  issuedDate?: string | Date | null;
  companyName?: string;
  signatoryName?: string;
}

export async function generateCertificateQrDataUrl(data: CertificateQrData): Promise<string> {
  const joinFormatted = data.joiningDate
    ? new Date(data.joiningDate).toLocaleDateString("en-IN", {
        day: "2-digit",
        month: "short",
        year: "numeric",
      })
    : "";
  const relieveFormatted = data.isCurrentlyWorking
    ? "Present"
    : data.relievingDate
    ? new Date(data.relievingDate).toLocaleDateString("en-IN", {
        day: "2-digit",
        month: "short",
        year: "numeric",
      })
    : "Present";
  const issueFormatted = data.issuedDate
    ? new Date(data.issuedDate).toLocaleDateString("en-IN", {
        day: "2-digit",
        month: "short",
        year: "numeric",
      })
    : new Date().toLocaleDateString("en-IN");

  const lines = [
    `=== B.K. ENGINEERING WORKS ===`,
    `EXPERIENCE CERTIFICATE VERIFICATION`,
    `--------------------------------`,
    `Certificate No: ${data.certificateNo}`,
    `Employee Name: ${data.employeeName}`,
    data.employeeCode ? `Employee ID: ${data.employeeCode}` : null,
    `Designation: ${data.designation}`,
    data.department ? `Department: ${data.department}` : null,
    `Service Period: ${joinFormatted} to ${relieveFormatted}`,
    data.workDuration ? `Tenure: ${data.workDuration}` : null,
    `Issued Date: ${issueFormatted}`,
    `Authorised By: ${data.signatoryName || "Authorised Signatory"}`,
    `Company: ${data.companyName || "B.K. ENGINEERING WORKS"}`,
    `Status: OFFICIALLY ISSUED & VALID`,
  ]
    .filter(Boolean)
    .join("\n");

  try {
    return await QRCode.toDataURL(lines, {
      errorCorrectionLevel: "M",
      margin: 1,
      width: 250,
      color: {
        dark: "#0f172a",
        light: "#ffffff",
      },
    });
  } catch (err) {
    console.error("QR Code generation error:", err);
    return "";
  }
}
