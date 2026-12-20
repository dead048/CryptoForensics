import React, { useState } from "react";
import { Form, Field, Button, api, Identifier } from "./ui";
export function SecuritySettings({ user, required, demo }: any) {
  const [secret, set] = useState("");
  const otp = (
    <Field
      name="otp"
      label="Authenticator code"
      autoComplete="one-time-code"
      inputMode="numeric"
      pattern="[0-9]{6}"
    />
  );
  if (demo && user.email.endsWith("@demo.test"))
    return (
      <div className="notice">
        This shared training account uses the demo role switcher. Authenticator
        enrollment is reserved for individual accounts.
      </div>
    );
  return (
    <div className="stack">
      <p>
        {user.email} ·{" "}
        {user.mfa
          ? "Authenticator enabled"
          : required
            ? "Enrollment required"
            : "Authenticator optional"}
      </p>
      {user.mfa && required ? (
        <p>
          Sign-in requires a password and a fresh code from your authenticator
          app.
        </p>
      ) : secret ? (
        <Form
          key="confirm"
          cancel={false}
          submit="Confirm enrollment"
          onSubmit={async (d) => {
            await api("session/confirm", d);
            location.reload();
          }}
        >
          <p>
            In your authenticator app, add a time-based entry for
            CryptoForensics. Enter the setup key below, then confirm with the
            six-digit code within five minutes. Keep this key private.
          </p>
          <Identifier v={secret} full />
          {otp}
        </Form>
      ) : (
        <Form
          key="password"
          cancel={false}
          submit={user.mfa ? "Disable authenticator" : "Set up authenticator"}
          onSubmit={async (d) => {
            const r = await api(
              user.mfa ? "session/disable" : "session/enroll",
              d,
            );
            if (user.mfa) location.reload();
            else set(r.secret);
          }}
        >
          <Field
            label="Current password"
            type="password"
            autoComplete="current-password"
            name="password"
          />
          {user.mfa && otp}
        </Form>
      )}
      {user.enrollment_required && (
        <Button
          onClick={async () => {
            await api("session/logout", {});
            location.href = "/login";
          }}
        >
          Sign out
        </Button>
      )}
    </div>
  );
}
