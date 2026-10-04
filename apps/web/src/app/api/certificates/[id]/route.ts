import { NextResponse } from "next/server";
import { prisma } from "@/lib/prisma";
import { ExperienceCertificateSchema } from "shared";

export async function GET(
  request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
    const certificate = await prisma.experienceCertificate.findUnique({
      where: { id },
      include: {
        worker: true,
      },
    });

    if (!certificate) {
      return NextResponse.json({ error: "Certificate not found" }, { status: 404 });
    }

    return NextResponse.json(certificate);
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}

export async function PUT(
  request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
    const json = await request.json();
    const result = ExperienceCertificateSchema.safeParse(json);

    if (!result.success) {
      return NextResponse.json({ error: result.error.format() }, { status: 400 });
    }

    const data = result.data;

    const updated = await prisma.experienceCertificate.update({
      where: { id },
      data: {
        certificateNo: data.certificateNo,
        workerId: data.workerId || null,
        employeeName: data.employeeName.trim(),
        fatherName: data.fatherName?.trim() || null,
        employeeCode: data.employeeCode?.trim() || null,
        designation: data.designation.trim(),
        department: data.department?.trim() || null,
        joiningDate: new Date(data.joiningDate),
        relievingDate: data.isCurrentlyWorking
          ? null
          : data.relievingDate
          ? new Date(data.relievingDate)
          : null,
        isCurrentlyWorking: Boolean(data.isCurrentlyWorking),
        workDuration: data.workDuration?.trim() || null,
        conductRemark: data.conductRemark?.trim() || null,
        issuedDate: data.issuedDate ? new Date(data.issuedDate) : undefined,
        signatoryName: data.signatoryName,
        signatoryDesignation: data.signatoryDesignation,
        notes: data.notes?.trim() || null,
      },
      include: {
        worker: true,
      },
    });

    return NextResponse.json(updated);
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}

export async function DELETE(
  request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
    await prisma.experienceCertificate.delete({
      where: { id },
    });
    return NextResponse.json({ success: true, message: "Certificate deleted successfully" });
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}
