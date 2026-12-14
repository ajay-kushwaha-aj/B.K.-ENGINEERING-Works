import { NextResponse } from "next/server";
import { prisma } from "@/lib/prisma";
import { ExperienceCertificateSchema } from "shared";

export async function GET(request: Request) {
  try {
    const { searchParams } = new URL(request.url);
    const action = searchParams.get("action") || "";
    const search = searchParams.get("search") || "";
    const workerId = searchParams.get("workerId") || "";

    // If requested next serial number
    if (action === "next-serial") {
      const currentYear = new Date().getFullYear();
      const prefix = `BK/${currentYear}/`;
      const latest = await prisma.experienceCertificate.findFirst({
        where: {
          OR: [
            { certificateNo: { startsWith: prefix } },
            { certificateNo: { startsWith: `BK/EXP/${currentYear}/` } },
          ],
        },
        orderBy: { certificateNo: "desc" },
      });

      let nextSeq = 1;
      if (latest) {
        const parts = latest.certificateNo.split("/");
        const lastSeq = parseInt(parts[parts.length - 1], 10);
        if (!isNaN(lastSeq)) {
          nextSeq = lastSeq + 1;
        }
      }

      const formattedSeq = String(nextSeq).padStart(4, "0");
      const nextSerial = `${prefix}${formattedSeq}`;
      return NextResponse.json({ nextSerial });
    }

    const where: any = {};
    if (workerId) {
      where.workerId = workerId;
    }
    if (search) {
      where.OR = [
        { employeeName: { contains: search, mode: "insensitive" } },
        { designation: { contains: search, mode: "insensitive" } },
        { certificateNo: { contains: search, mode: "insensitive" } },
        { department: { contains: search, mode: "insensitive" } },
        { employeeCode: { contains: search, mode: "insensitive" } },
      ];
    }

    const certificates = await prisma.experienceCertificate.findMany({
      where,
      include: {
        worker: true,
      },
      orderBy: { issuedDate: "desc" },
    });

    return NextResponse.json(certificates);
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}

export async function POST(request: Request) {
  try {
    const json = await request.json();
    const result = ExperienceCertificateSchema.safeParse(json);

    if (!result.success) {
      return NextResponse.json({ error: result.error.format() }, { status: 400 });
    }

    const inputData = result.data;
    const currentYear = new Date().getFullYear();

    // Use transaction to generate sequential Certificate Number: BK/EXP/{YEAR}/{SEQ}
    const certificate = await prisma.$transaction(async (tx) => {
      let certificateNo = inputData.certificateNo;

      if (!certificateNo || certificateNo.trim() === "") {
        const prefix = `BK/${currentYear}/`;
        const latest = await tx.experienceCertificate.findFirst({
          where: {
            OR: [
              { certificateNo: { startsWith: prefix } },
              { certificateNo: { startsWith: `BK/EXP/${currentYear}/` } },
            ],
          },
          orderBy: { certificateNo: "desc" },
        });

        let nextSeq = 1;
        if (latest) {
          const parts = latest.certificateNo.split("/");
          const lastSeq = parseInt(parts[parts.length - 1], 10);
          if (!isNaN(lastSeq)) {
            nextSeq = lastSeq + 1;
          }
        }

        const formattedSeq = String(nextSeq).padStart(4, "0");
        certificateNo = `${prefix}${formattedSeq}`;
      }

      let employeeCode = inputData.employeeCode?.trim();
      if (!employeeCode || employeeCode === "") {
        const yy = (inputData.joiningDate ? new Date(inputData.joiningDate) : new Date())
          .getFullYear()
          .toString()
          .slice(-2);
        const count = await tx.experienceCertificate.count();
        employeeCode = `BK-EMP-${yy}${String(count + 1).padStart(3, "0")}`;
      }

      return tx.experienceCertificate.create({
        data: {
          certificateNo,
          workerId: inputData.workerId || null,
          employeeName: inputData.employeeName.trim(),
          fatherName: inputData.fatherName?.trim() || null,
          employeeCode,
          designation: inputData.designation.trim(),
          department: inputData.department?.trim() || null,
          joiningDate: new Date(inputData.joiningDate),
          relievingDate: inputData.isCurrentlyWorking
            ? null
            : inputData.relievingDate
            ? new Date(inputData.relievingDate)
            : null,
          isCurrentlyWorking: Boolean(inputData.isCurrentlyWorking),
          workDuration: inputData.workDuration?.trim() || null,
          conductRemark:
            inputData.conductRemark?.trim() ||
            "During the tenure with us, their performance, conduct, and character were found to be exemplary and sincere.",
          issuedDate: inputData.issuedDate ? new Date(inputData.issuedDate) : new Date(),
          signatoryName: inputData.signatoryName || "Birendra Kumar Singh",
          signatoryDesignation: inputData.signatoryDesignation || "Authorised Signatory",
          notes: inputData.notes?.trim() || null,
        },
        include: {
          worker: true,
        },
      });
    });

    return NextResponse.json(certificate, { status: 201 });
  } catch (error: any) {
    console.error("Experience certificate creation error:", error);
    return NextResponse.json({ error: error.message || "Failed to create certificate" }, { status: 500 });
  }
}
