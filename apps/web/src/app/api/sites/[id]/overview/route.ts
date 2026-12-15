import { NextResponse } from "next/server";
import { prisma } from "@/lib/prisma";
import { getCurrentUser } from "@/lib/api-auth";

export async function GET(
  request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const requester = await getCurrentUser(request);
    if (!requester) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const { id: siteId } = await params;

    if (requester.role !== "ADMIN") {
      const access = await prisma.siteAccess.findFirst({
        where: {
          userId: requester.id,
          OR: [{ siteId }, { siteId: null }],
        },
      });
      if (!access) {
        return NextResponse.json({ error: "Forbidden: No access to this site" }, { status: 403 });
      }
    }

    const now = new Date();
    const todayKey = now.toISOString().slice(0, 10);
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
    const monthEnd = new Date(now.getFullYear(), now.getMonth() + 1, 0, 23, 59, 59);
    const daysInMonth = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();

    const [site, workers, monthAtt, toolsAndMaterials] = await Promise.all([
      prisma.site.findUnique({
        where: { id: siteId },
        include: {
          contract: true,
          siteAccess: {
            include: {
              user: { select: { id: true, name: true, email: true, phone: true, role: true } },
            },
          },
        },
      }),
      prisma.worker.findMany({
        where: { siteId },
        orderBy: { name: "asc" },
      }),
      prisma.attendance.findMany({
        where: { date: { gte: monthStart, lte: monthEnd } },
      }),
      prisma.materialIssue.findMany({
        where: { siteId },
        include: { product: true },
        orderBy: { createdAt: "desc" },
      }),
    ]);

    if (!site) {
      return NextResponse.json({ error: "Site not found" }, { status: 404 });
    }

    let todayPresent = 0;
    let todayAbsent = 0;
    let todayHalfDay = 0;
    let totalMonthSalary = 0;

    const enrichedWorkers = workers.map((w) => {
      const wAtt = monthAtt.filter((a) => a.workerId === w.id);
      let todayStatus = "UNMARKED";
      let presentDays = 0;
      let otHours = 0;

      for (const a of wAtt) {
        if (a.date.toISOString().slice(0, 10) === todayKey) {
          todayStatus = a.status;
        }
        if (a.status === "PRESENT") presentDays += 1;
        else if (a.status === "HALF_DAY") presentDays += 0.5;
        otHours += Number(a.overtimeHours || 0);
      }

      if (w.status === "ACTIVE") {
        if (todayStatus === "PRESENT") todayPresent++;
        if (todayStatus === "ABSENT") todayAbsent++;
        if (todayStatus === "HALF_DAY") todayHalfDay++;
      }

      const basic = Number(w.basicSalary || 0);
      const dailyRate = w.salaryType === "DAILY" ? basic : daysInMonth > 0 ? basic / daysInMonth : 0;
      const earned = presentDays * dailyRate + otHours * (dailyRate / 8);
      totalMonthSalary += earned;

      return {
        ...w,
        todayStatus,
        monthPresentDays: presentDays,
        monthOtHours: otHours,
        monthEarnedSalary: Number(earned.toFixed(2)),
      };
    });

    return NextResponse.json({
      site,
      workers: enrichedWorkers,
      todaySummary: {
        present: todayPresent,
        absent: todayAbsent,
        halfDay: todayHalfDay,
        totalActive: workers.filter((w) => w.status === "ACTIVE").length,
      },
      totalMonthSalary: Number(totalMonthSalary.toFixed(2)),
      toolsAndMaterials,
    });
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}
