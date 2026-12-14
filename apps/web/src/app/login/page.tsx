"use client";

import * as React from "react";
import { useRouter } from "next/navigation";
import { useForm } from "react-hook-form";
import { z } from "zod";
import { zodResolver } from "@hookform/resolvers/zod";
import { Logo } from "@/components/ui/logo";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Card, CardHeader, CardTitle, CardDescription, CardContent, CardFooter } from "@/components/ui/card";
import { supabase } from "@/lib/supabase";

const loginSchema = z.object({
  email: z.string().email("Please enter a valid email address"),
  password: z.string().min(6, "Password must be at least 6 characters long"),
});

type LoginFields = z.infer<typeof loginSchema>;

export default function LoginPage() {
  const router = useRouter();
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [isLoading, setIsLoading] = React.useState(false);

  React.useEffect(() => {
    const {
      data: { subscription },
    } = supabase.auth.onAuthStateChange((event) => {
      if (
        event === "PASSWORD_RECOVERY" ||
        window.location.hash.includes("type=recovery") ||
        window.location.hash.includes("type=invite")
      ) {
        router.push("/login/reset-password");
      }
    });

    if (
      window.location.hash.includes("type=recovery") ||
      window.location.hash.includes("type=invite") ||
      window.location.hash.includes("access_token=")
    ) {
      router.push("/login/reset-password");
    }

    return () => {
      subscription.unsubscribe();
    };
  }, [router]);

  const [view, setView] = React.useState<"login" | "forgot" | "success">("login");
  const [forgotEmail, setForgotEmail] = React.useState("");
  const [forgotError, setForgotError] = React.useState<string | null>(null);
  const [forgotLoading, setForgotLoading] = React.useState(false);

  const {
    register,
    handleSubmit,
    formState: { errors },
  } = useForm<LoginFields>({
    resolver: zodResolver(loginSchema),
    defaultValues: {
      email: "",
      password: "",
    },
  });

  const onSubmit = async (data: LoginFields) => {
    setIsLoading(true);
    setErrorMsg(null);

    try {
      const profileRes = await fetch(`/api/users/profile?email=${encodeURIComponent(data.email)}`);
      const profile = await profileRes.json();

      if (!profileRes.ok || !profile) {
        throw new Error(profile?.error || "You are not authorized to log into this ERP.");
      }

      if (profile.status === "INACTIVE") {
        throw new Error("Your account is deactivated. Please contact the administrator.");
      }

      const { data: authData, error: authError } = await supabase.auth.signInWithPassword({
        email: data.email,
        password: data.password,
      });

      if (authError) {
        throw authError;
      }

      const sessionToken = authData.session?.access_token || "";

      localStorage.setItem(
        "bk_session",
        JSON.stringify({
          user: {
            id: profile.id,
            email: profile.email,
            name: profile.name,
            role: profile.role,
            status: profile.status,
          },
          token: sessionToken,
          isMock: false,
        })
      );

      router.push("/dashboard");
    } catch (err: any) {
      console.error(err);
      setErrorMsg(err.message || "Invalid email or password. Please try again.");
    } finally {
      setIsLoading(false);
    }
  };

  const handleForgotSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!forgotEmail || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(forgotEmail)) {
      setForgotError("Please enter a valid email address");
      return;
    }
    setForgotLoading(true);
    setForgotError(null);

    try {
      const { error } = await supabase.auth.resetPasswordForEmail(forgotEmail, {
        redirectTo: `${window.location.origin}/login/reset-password`,
      });

      if (error) {
        throw error;
      }

      setView("success");
    } catch (err: any) {
      console.error(err);
      setForgotError(err.message || "Failed to send reset link. Please try again.");
    } finally {
      setForgotLoading(false);
    }
  };

  const capabilities = [
    {
      title: "Pipeline & Piping",
      desc: "Industrial pipelines & valves",
      icon: (
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.75" strokeLinecap="round" strokeLinejoin="round" className="w-5 h-5">
          <path d="M2 9h8v6H2zM14 9h8v6h-8z" />
          <path d="M10 12h4M6 9v6M18 9v6" />
        </svg>
      ),
    },
    {
      title: "Welding & Fabrication",
      desc: "Heavy structural welding",
      icon: (
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.75" strokeLinecap="round" strokeLinejoin="round" className="w-5 h-5">
          <path d="M4 20L13 11M11 9l4 4M14 10l6-6" />
          <path d="M18 6h3M17 4v3" />
        </svg>
      ),
    },
    {
      title: "Plant Erection",
      desc: "Factory setup & structures",
      icon: (
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.75" strokeLinecap="round" strokeLinejoin="round" className="w-5 h-5">
          <path d="M3 21h18M5 21v-8l4 3v-5l4 3V7l4 4v10" />
        </svg>
      ),
    },
    {
      title: "Heavy Fabrication",
      desc: "Precision steel products",
      icon: (
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.75" strokeLinecap="round" strokeLinejoin="round" className="w-5 h-5">
          <path d="M6 3h12M6 21h12M12 3v18M9 7h6M9 17h6" />
        </svg>
      ),
    },
  ];

  return (
    <div className="min-h-screen w-full flex items-center justify-center bg-background py-12 px-4 sm:px-6 lg:px-8">
      <div className="w-full max-w-5xl grid grid-cols-1 lg:grid-cols-12 gap-8 lg:gap-12 items-center">
        {/* Left: Architectural Company Spec Panel */}
        <div className="lg:col-span-6 flex flex-col items-start text-left space-y-6">
          <Logo size={64} showText={true} showTagline={true} />

          <div className="space-y-2 pt-2">
            <h1 className="text-2xl sm:text-3xl font-semibold tracking-tight text-foreground">
              Enterprise Resource & GST Billing Portal
            </h1>
            <p className="text-sm text-muted-foreground max-w-md leading-relaxed">
              Manage site operations, workforce attendance, GST invoicing, inventory, and client ledgers from one unified system.
            </p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 w-full pt-2">
            {capabilities.map((cap) => (
              <div
                key={cap.title}
                className="flex items-start gap-3 p-3.5 rounded-xl bg-card border border-border shadow-2xs"
              >
                <div className="p-2 rounded-lg bg-primary/10 text-primary dark:bg-blue-500/15 dark:text-blue-400 shrink-0">
                  {cap.icon}
                </div>
                <div className="min-w-0">
                  <h2 className="text-sm font-semibold text-foreground">{cap.title}</h2>
                  <p className="text-xs text-muted-foreground mt-0.5">{cap.desc}</p>
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Right: Sign In Card */}
        <div className="lg:col-span-6 w-full max-w-md mx-auto lg:ml-auto">
          <Card className="border-border shadow-sm p-6 sm:p-8">
            {view === "login" && (
              <>
                <CardHeader>
                  <CardTitle className="text-xl font-semibold">Sign in to ERP</CardTitle>
                  <CardDescription>
                    Enter your credentials to access your workspace
                  </CardDescription>
                </CardHeader>
                <CardContent>
                  <form onSubmit={handleSubmit(onSubmit)} className="space-y-4">
                    {errorMsg && (
                      <div className="p-3 bg-rose-500/10 border border-rose-500/20 rounded-lg text-rose-600 dark:text-rose-400 text-xs font-medium">
                        {errorMsg}
                      </div>
                    )}

                    <Input
                      label="Email Address"
                      type="email"
                      placeholder="owner@bkengineering.com"
                      error={errors.email?.message}
                      {...register("email")}
                    />

                    <div className="space-y-1.5">
                      <Input
                        label="Password"
                        type="password"
                        placeholder="Enter password"
                        error={errors.password?.message}
                        {...register("password")}
                      />
                      <div className="flex items-center justify-end">
                        <button
                          type="button"
                          onClick={() => {
                            setForgotEmail("");
                            setForgotError(null);
                            setView("forgot");
                          }}
                          className="text-xs font-medium text-primary dark:text-blue-400 hover:underline cursor-pointer"
                        >
                          Forgot password?
                        </button>
                      </div>
                    </div>

                    <Button type="submit" className="w-full" isLoading={isLoading}>
                      Sign In
                    </Button>
                  </form>
                </CardContent>
              </>
            )}

            {view === "forgot" && (
              <>
                <CardHeader>
                  <CardTitle className="text-xl font-semibold">Reset Password</CardTitle>
                  <CardDescription>
                    Enter your email address and we will send you a link to reset your password.
                  </CardDescription>
                </CardHeader>
                <CardContent>
                  <form onSubmit={handleForgotSubmit} className="space-y-4">
                    {forgotError && (
                      <div className="p-3 bg-rose-500/10 border border-rose-500/20 rounded-lg text-rose-600 dark:text-rose-400 text-xs font-medium">
                        {forgotError}
                      </div>
                    )}

                    <Input
                      label="Email Address"
                      type="email"
                      placeholder="owner@bkengineering.com"
                      value={forgotEmail}
                      onChange={(e) => setForgotEmail(e.target.value)}
                    />

                    <div className="space-y-2.5 pt-1">
                      <Button type="submit" className="w-full" isLoading={forgotLoading}>
                        Send Reset Link
                      </Button>
                      <button
                        type="button"
                        onClick={() => setView("login")}
                        className="w-full text-center text-xs font-medium text-muted-foreground hover:text-foreground transition-colors cursor-pointer py-1"
                      >
                        Back to Sign In
                      </button>
                    </div>
                  </form>
                </CardContent>
              </>
            )}

            {view === "success" && (
              <>
                <CardHeader>
                  <div className="flex justify-center mb-2">
                    <div className="h-12 w-12 rounded-full bg-emerald-500/10 flex items-center justify-center text-emerald-600 dark:text-emerald-400">
                      <svg className="h-6 w-6 stroke-current" fill="none" viewBox="0 0 24 24">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M5 13l4 4L19 7" />
                      </svg>
                    </div>
                  </div>
                  <CardTitle className="text-center text-xl font-semibold">Reset Link Sent</CardTitle>
                  <CardDescription className="text-center">
                    Check your email account for password recovery instructions.
                  </CardDescription>
                </CardHeader>
                <CardContent className="space-y-4">
                  <p className="text-sm text-center text-muted-foreground leading-relaxed">
                    We have dispatched a verification email to <strong className="text-foreground">{forgotEmail}</strong>.
                    Please follow the instructions inside the message to restore access.
                  </p>
                  <Button
                    type="button"
                    variant="outline"
                    className="w-full"
                    onClick={() => setView("login")}
                  >
                    Back to Sign In
                  </Button>
                </CardContent>
              </>
            )}

            <CardFooter className="justify-center text-center">
              <span className="text-xs text-muted-foreground">
                B.K. Engineering Works • Mandya, Karnataka
              </span>
            </CardFooter>
          </Card>
        </div>
      </div>
    </div>
  );
}
