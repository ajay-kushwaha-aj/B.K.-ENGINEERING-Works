import { NextResponse } from "next/server";
import { prisma } from "@/lib/prisma";
import { getCurrentUser } from "@/lib/api-auth";
import { createClient } from "@supabase/supabase-js";

// Initialize Supabase admin client for invites if credentials are present
const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
const supabaseServiceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
const supabaseAdmin = supabaseUrl && supabaseServiceKey 
  ? createClient(supabaseUrl, supabaseServiceKey, {
      auth: {
        autoRefreshToken: false,
        persistSession: false
      }
    })
  : null;

export async function GET(request: Request) {
  try {
    const requester = await getCurrentUser(request);
    console.log("[DEBUG /api/users GET] requester loaded:", requester);
    if (!requester || requester.role !== "ADMIN") {
      return NextResponse.json({ error: "Forbidden: Admin access required" }, { status: 403 });
    }

    

    const users = await prisma.user.findMany({
      include: {
        siteAccess: {
          include: {
            contract: true,
            site: true
          }
        }
      },
      orderBy: { createdAt: "desc" }
    });

    return NextResponse.json(users);
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}

export async function POST(request: Request) {
  try {
    const requester = await getCurrentUser(request);
    console.log("[DEBUG /api/users POST] requester loaded:", requester);
    if (!requester || requester.role !== "ADMIN") {
      return NextResponse.json({ error: "Forbidden: Admin access required" }, { status: 403 });
    }

    const json = await request.json();
    const { email, name, phone, role, password } = json;

    if (!email || !name) {
      return NextResponse.json({ error: "Email and Name are required" }, { status: 400 });
    }

    const normalizedEmail = String(email).trim().toLowerCase();
    const targetRole = role === "ADMIN" ? "ADMIN" : "SITE_MANAGER";

    // Check duplicate in DB
    const existing = await prisma.user.findUnique({ where: { email: normalizedEmail } });
    if (existing) {
      return NextResponse.json({ error: "User already exists with this email" }, { status: 400 });
    }

    let supabaseId = `usr_${Date.now()}`;

    // Create directly with password (confirmed) if password provided, otherwise invite via email
    if (supabaseAdmin) {
      if (password && String(password).length >= 6) {
        const { data, error } = await supabaseAdmin.auth.admin.createUser({
          email: normalizedEmail,
          password: String(password),
          email_confirm: true,
          user_metadata: { name, phone },
        });
        if (error) {
          return NextResponse.json({ error: `Supabase user creation failed: ${error.message}` }, { status: 400 });
        }
        if (data.user) {
          supabaseId = data.user.id;
        }
      } else {
        const { data, error } = await supabaseAdmin.auth.admin.inviteUserByEmail(normalizedEmail, {
          data: { name, phone },
          redirectTo: `${new URL(request.url).origin}/login`
        });

        if (error) {
          return NextResponse.json({ error: `Supabase invite failed: ${error.message}` }, { status: 400 });
        }

        if (data.user) {
          supabaseId = data.user.id;
        }
      }
    }

    // Save to Prisma User table
    const newUser = await prisma.user.create({
      data: {
        id: supabaseId,
        email: normalizedEmail,
        name,
        phone: phone || null,
        role: targetRole,
        status: "ACTIVE",
        createdById: requester.id
      }
    });

    return NextResponse.json(newUser);
  } catch (error: any) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }
}
