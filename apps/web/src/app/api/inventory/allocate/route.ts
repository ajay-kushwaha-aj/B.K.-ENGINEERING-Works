import { NextResponse } from "next/server";
import { prisma } from "@/lib/prisma";

export async function GET(request: Request) {
  try {
    const { searchParams } = new URL(request.url);
    const siteId = searchParams.get("siteId") || "";

    const [allocations, sites] = await Promise.all([
      prisma.materialIssue.findMany({
        where: {
          ...(siteId ? { siteId } : {}),
        },
        include: {
          product: true,
          site: {
            include: { contract: true },
          },
        },
        orderBy: { createdAt: "desc" },
      }),
      prisma.site.findMany({
        include: { contract: true },
        orderBy: { name: "asc" },
      }),
    ]);

    return NextResponse.json({ allocations, sites });
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}

export async function POST(request: Request) {
  try {
    const json = await request.json();
    const { siteId, productId, qty, reason, allocatedBy } = json;

    if (!siteId || !productId || !qty || Number(qty) <= 0) {
      return NextResponse.json(
        { error: "siteId, productId, and positive qty are required" },
        { status: 400 }
      );
    }

    const quantity = Number(qty);

    const result = await prisma.$transaction(async (tx) => {
      const site = await tx.site.findUnique({ where: { id: siteId } });
      if (!site) throw new Error("Selected site not found");

      const product = await tx.product.findUnique({ where: { id: productId } });
      if (!product) throw new Error("Selected equipment/item not found");

      const issue = await tx.materialIssue.create({
        data: {
          siteId,
          productId,
          qty: quantity,
          reason: reason || `Allocated to ${site.name}`,
          approvalStatus: "APPROVED",
          createdByUserId: "admin",
          createdByName: allocatedBy || "Admin",
        },
        include: {
          product: true,
          site: true,
        },
      });

      await tx.stockMovement.create({
        data: {
          productId,
          type: "OUT",
          qty: quantity,
          reason: `Allocated to site: ${site.name}${reason ? ` (${reason})` : ""}`,
        },
      });

      await tx.product.update({
        where: { id: productId },
        data: {
          stockQty: { decrement: quantity },
        },
      });

      return issue;
    });

    return NextResponse.json(result, { status: 201 });
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}
