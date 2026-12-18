import Keycloak from "keycloak-js";
export const auth = new Keycloak({
  url: import.meta.env.VITE_KEYCLOAK_URL || "http://127.0.0.1:8080",
  realm: "access-control",
  clientId: "swagger",
});
export async function api(path, method = "GET", body, signal) {
  if (auth.authenticated)
    await auth.updateToken(30).catch(() => {
      throw Error("Сеанс завершён. Войдите снова.");
    });
  const base = import.meta.env.VITE_API_BASE ?? "/api";
  const res = await fetch(base + path, {
    signal,
    method,
    headers: {
      Authorization: "Bearer " + auth.token,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  }).catch((e) => {
    if (signal?.aborted) throw e;
    throw Error("Нет связи с сервером");
  });
  if (res.status === 204) return;
  const data = await res.json().catch(() => null);
  if (!res.ok || !data)
    throw Object.assign(
      Error(data?.message || "Сервер не ответил. Проверьте подключение."),
      { status: res.status },
    );
  return data;
}
