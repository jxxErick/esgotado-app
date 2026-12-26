// The phone app's side of the login: the page that it opens, and what comes back from there.

import { createHash, randomBytes } from "node:crypto";
import { BASE, env, expect } from "./stack.mjs";

export const APP_CLIENT = "soldout-mobile";
export const RETURN_ADDRESS = "br.dev.erick.soldout:/login";
export const LOGIN_PATH = "/auth/realms/soldout/protocol/openid-connect";

/** With the app's address, PKCE and the 30-day login: whatever the client lacks comes back as an error instead. */
export async function openLoginPage() {
  const verifier = randomBytes(48).toString("base64url");
  const nonce = randomBytes(16).toString("base64url");
  const page = await fetch(
    `${BASE}${LOGIN_PATH}/auth?${new URLSearchParams({
      client_id: APP_CLIENT,
      redirect_uri: RETURN_ADDRESS,
      response_type: "code",
      scope: "openid offline_access",
      nonce,
      code_challenge: createHash("sha256").update(verifier).digest("base64url"),
      code_challenge_method: "S256",
    })}`,
    { redirect: "manual" },
  );
  const refusal = new URL(page.headers.get("location") ?? BASE).searchParams.get("error_description");
  expect(page.status === 200, `a página de login do app deu ${page.status}${refusal ? `: ${refusal}` : ""}`);
  return { page, verifier, nonce };
}

/** Fills in the page as a demo user, and gives the code that goes back to the app. */
export async function signIn(username) {
  const { page, ...asked } = await openLoginPage();
  const [, action] = (await page.text()).match(/<form[^>]+action="([^"]+)"/) ?? [];
  expect(Boolean(action), "a página de login do app não tem um formulário");
  const answer = await fetch(action.replaceAll("&amp;", "&"), {
    method: "POST",
    redirect: "manual",
    headers: {
      Cookie: page.headers
        .getSetCookie()
        .map((cookie) => cookie.split(";")[0])
        .join("; "),
    },
    body: new URLSearchParams({ username, password: env.DEMO_PASSWORD }),
  });
  const back = answer.headers.get("location") ?? "";
  expect(back.startsWith(RETURN_ADDRESS), `não consegui entrar no app como ${username} (${answer.status})`);
  return { ...asked, code: new URL(back).searchParams.get("code") };
}
