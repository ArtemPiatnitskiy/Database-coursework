import Request from "./Request";
import React, { useState as state, useEffect as effect, useRef } from "react";
import { createRoot } from "react-dom/client";
import {
  LogOut,
  Layers,
  ChevronLeft,
  ChevronRight,
  Plus,
  Menu,
  X,
  RefreshCw,
} from "lucide-react";
import { auth, api } from "./api";
import { pages, labels, words } from "./pages";
import "./style.css";

const root = createRoot(document.getElementById("root"));
const redirectUri = location.origin + "/";
const session = () => auth.logout({ redirectUri });
function Login({ error }) {
  return (
    <main className="login">
      <Layers size={44} />
      <h1>Управление доступом к ресурсам проектов</h1>
      {error && <p role="alert">{error}</p>}
      <button
        className="primary"
        onClick={() =>
          error ? location.replace(redirectUri) : auth.login({ redirectUri })
        }
      >
        {error ? "Повторить вход" : "Войти через Keycloak"}
      </button>
    </main>
  );
}
async function start() {
  try {
    if (
      !(await auth.init({
        checkLoginIframe: false,
        pkceMethod: "S256",
        redirectUri,
      }))
    )
      return root.render(<Login />);
    const scope = async (path) =>
      api(path + (path.includes("?") ? "&limit=100" : "?limit=1")).catch(
        (e) => {
          if (e.status !== 403) throw e;
        },
      );
    const [projects, admin] = await Promise.all([
      scope("/projects"),
      scope("/admin-assignments?employee_id=" + auth.tokenParsed.employee_id),
    ]);
    root.render(
      <App
        projects={projects}
        global={!!admin}
        superuser={admin?.items.some((a) => a.admin_role === "superadmin")}
      />,
    );
  } catch (e) {
    root.render(<Login error={e.message || "Не удалось войти"} />);
  }
}
start();
function display(k, v) {
  if (v == null) return "—";
  if (Array.isArray(v)) return v.join(", ") || "—";
  if (k.endsWith("_at"))
    return new Date(v).toLocaleString("ru-RU", {
      dateStyle: "short",
      timeStyle: "short",
    });
  return [
    "operation",
    "admin_role",
    "admin_role_code",
    "status",
    "action",
  ].includes(k)
    ? words[v] || v
    : v;
}
function Picker({ path, k, pick }) {
  const [offset, move] = state(null),
    [data, set] = state(),
    [error, fail] = state("");
  effect(() => {
    if (offset === null) return;
    const ctrl = new AbortController();
    set(null);
    fail("");
    api(path + "?limit=10&offset=" + offset, "GET", undefined, ctrl.signal)
      .then(set)
      .catch((e) => {
        if (!ctrl.signal.aborted) fail(e.message);
      });
    return () => ctrl.abort();
  }, [offset, path]);
  if (offset === null)
    return (
      <button type="button" onClick={() => move(0)}>
        Выбрать из списка
      </button>
    );
  return (
    <div className="picker">
      {error ||
        (!data
          ? "Загрузка…"
          : !data.items.length
            ? "Нет записей"
            : data.items.map((r) => {
                const id = r[k === "permission_ids" ? "permission_id" : k];
                return (
                  <button
                    key={id}
                    type="button"
                    onClick={() => {
                      pick(id);
                      move(null);
                    }}
                  >
                    №{id} ·{" "}
                    {r.full_name ||
                      (words[r.name] &&
                        k === "operation_id" &&
                        words[r.name]) ||
                      r.name ||
                      (r.document_name &&
                        r.document_name + " · " + words[r.operation_name]) ||
                      "Документ №" +
                        r.document_id +
                        ", операция №" +
                        r.operation_id}
                  </button>
                );
              }))}
      <footer>
        <button
          type="button"
          disabled={!offset}
          onClick={() => move(offset - 10)}
        >
          Назад
        </button>
        <button
          type="button"
          disabled={!data || offset + 10 >= data.total}
          onClick={() => move(offset + 10)}
        >
          Далее
        </button>
        <button type="button" onClick={() => move(null)}>
          Скрыть
        </button>
      </footer>
    </div>
  );
}
function Field({ k, value, change, filter = false, superuser, read }) {
  const choices =
    k === "action" ? ["grant", "revoke"] : k === "status"
      ? ["pending", "approved", "rejected", "cancelled"]
      : k === "admin_role"
        ? superuser
          ? ["project_admin", "system_admin", "superadmin"]
          : ["project_admin"]
        : null;
  const props = {
    value: value ?? "",
    onChange: (e) => change(e.target.value),
    required:
      !filter &&
      !["content", "permission_ids", "reason", "comment"].includes(k),
  };
  return (
    <label>
      {labels[k]}
      {choices ? (
        <select {...props}>
          {filter && <option value="">Все</option>}
          {choices.map((v) => (
            <option key={v} value={v}>
              {words[v]}
            </option>
          ))}
        </select>
      ) : ["content", "comment", "basis", "reason"].includes(k) ? (
        <textarea
          readOnly={read}
          {...props}
          rows={k === "content" ? 14 : 3}
          maxLength={k === "content" ? undefined : 2000}
        />
      ) : k.endsWith("_id") ? (
        <input {...props} type="number" min="1" max={Number.MAX_SAFE_INTEGER} />
      ) : filter ? (
        <input {...props} type="datetime-local" />
      ) : (
        <input
          {...props}
          maxLength={k === "permission_ids" ? undefined : 256}
          pattern={
            k === "permission_ids"
              ? String.raw`\s*[1-9]\d*(?:\s*,\s*[1-9]\d*)*\s*`
              : undefined
          }
        />
      )}
    </label>
  );
}
function Editor({ spec: s, close, done, project, global, superuser }) {
  const ref = useRef();
  const [values, set] = state({ admin_role: "project_admin", ...s.values });
  const pid = values.project_id || s.fixed.project_id || project?.project_id;
  const sources = {
    employee_id: global && "/employees",
    project_id: project && "/projects",
  };
  if (project && pid)
    for (const [field, route] of Object.entries({
      member_id: "members",
      role_id: "roles",
      document_id: "documents",
      operation_id: "operations",
      permission_ids: "permissions",
    }))
      sources[field] = "/projects/" + pid + "/" + route;
  const [busy, wait] = state(false),
    [error, fail] = state("");
  effect(() => {
    ref.current.showModal();
  }, []);
  async function submit(e) {
    e.preventDefault();
    const body = { ...s.fixed };
    for (const k of s.fields.split(" ").filter(Boolean)) {
      let v = values[k] ?? "";
      if (
        k === "project_id" &&
        s.fields.includes("admin_role") &&
        values.admin_role !== "project_admin"
      )
        continue;
      if (k === "permission_ids")
        v = String(v).trim() ? String(v).split(",").map(Number) : [];
      else if (k.endsWith("_id")) v = Number(v);
      else if (k !== "content") v = v.trim();
      if (v === "" && ["comment", "reason"].includes(k)) continue;
      body[k] = v;
    }
    wait(true);
    try {
      await api(
        s.url +
          (s.method === "DELETE" && body.basis
            ? "?" + new URLSearchParams(body)
            : ""),
        s.method,
        s.method === "DELETE" ? undefined : body,
      );
      done();
    } catch (e) {
      fail(e.message);
      wait(false);
    }
  }
  return (
    <dialog ref={ref} onCancel={(e) => (busy ? e.preventDefault() : close())}>
      <form onSubmit={submit}>
        <header>
          <h2>{s.title}</h2>
          <button
            type="button"
            disabled={busy}
            onClick={close}
            aria-label="Закрыть"
          >
            <X />
          </button>
        </header>
        {s.note && <p>{s.note}</p>}
        {s.fields
          .split(" ")
          .filter(
            (k) =>
              k &&
              !(
                k === "project_id" &&
                s.fields.includes("admin_role") &&
                values.admin_role !== "project_admin"
              ),
          )
          .map((k) => (
            <div key={k}>
              <Field
                superuser={superuser}
                read={s.read}
                k={k}
                value={values[k]}
                change={(v) => set({ ...values, [k]: v })}
              />
              {sources[k] && (
                <Picker
                  path={sources[k]}
                  k={k}
                  pick={(v) =>
                    set({
                      ...values,
                      [k]:
                        k === "permission_ids"
                          ? [
                              ...new Set([
                                ...String(values[k] || "")
                                  .split(",")
                                  .map(Number)
                                  .filter(Boolean),
                                v,
                              ]),
                            ].join(", ")
                          : v,
                    })
                  }
                />
              )}
            </div>
          ))}
        {error && <p role="alert">{error}</p>}
        <footer>
          <button type="button" disabled={busy} onClick={close}>
            {s.read ? "Закрыть" : "Отмена"}
          </button>
          {!s.read && (
            <button
              disabled={busy}
              className={s.method === "DELETE" ? "danger" : "primary"}
            >
              {busy ? "Сохранение…" : s.confirm || s.title}
            </button>
          )}
        </footer>
      </form>
    </dialog>
  );
}
function App({ projects, global, superuser }) {
  const [project, select] = state(projects?.items[0]),
    [key, go] = state(projects ? "projects" : "access"),
    [menu, toggle] = state(false),
    [version, reload] = state(0);
  function nav(k) {
    go(k);
    toggle(false);
  }
  function group(title, keys) {
    return (
      <nav>
        <small>{title}</small>
        {keys.split(" ").map((k) => {
          const { title, icon: Icon } = pages[k];
          return (
            <button
              key={k}
              aria-current={key === k ? "page" : undefined}
              onClick={() => nav(k)}
            >
              <Icon />
              {title}
            </button>
          );
        })}
      </nav>
    );
  }
  return (
    <>
      <aside className={menu ? "open" : ""}>
        <strong>
          <Layers />
          Управление доступом
        </strong>
        {group("Личное", "access mine")}
        {projects &&
          group(
            "Проекты",
            project
              ? "projects members docs ops permissions roles assign requests"
              : "projects",
          )}
        {projects && project && group("Проектные роли", "roleHistory current pending")}
        {projects && project && group("Статистика проекта", "monthly slow usage")}
        {global && group("Организация", "employees admins history")}
        {global && group("Статистика администрирования", "adminMonthly report")}
      </aside>
      <main>
        <header className="bar">
          <button
            className="mobile"
            onClick={() => toggle(!menu)}
            aria-label="Меню"
          >
            <Menu />
          </button>
          {project && (
            <button className="project" onClick={() => nav("projects")}>
              №{project.project_id} · {project.name}
            </button>
          )}
          <span>
            {auth.tokenParsed.preferred_username || "Сотрудник"} · №
            {auth.tokenParsed.employee_id}
          </span>
          <button onClick={session} title="Выйти" aria-label="Выйти">
            <LogOut />
          </button>
        </header>
        <section>
          <List
            key={key + version}
            id={key}
            project={project}
            global={global}
            superuser={superuser}
            choose={(r) => {
              select(r);
              nav("members");
            }}
            update={(r) => select(r)}
            refresh={() => reload(version + 1)}
          />
        </section>
      </main>
    </>
  );
}

function List({ id, project, global, superuser, choose, update, refresh }) {
  const p = pages[id],
    pid = project?.project_id,
    path = p.path.replace("@", pid);
  const [data, set] = state(),
    [err, fail] = state(""),
    [modal, edit] = state(),
    [notice, tell] = state("");
  const [offset, move] = state(0),
    [limit, size] = state(25),
    [sort, order] = state(p.sort[0]),
    [inputs, type] = state({}),
    [filters, apply] = state({}),
    [rev, reload] = state(0);
  const load = () => reload((r) => r + 1);
  effect(() => {
    const controller = new AbortController();
    set(null);
    fail("");
    api(
      path +
        "?" +
        new URLSearchParams({
          limit,
          offset,
          ...(sort && { sort }),
          ...filters,
        }),
      "GET",
      undefined,
      controller.signal,
    )
      .then((result) => {
        if (controller.signal.aborted) return;
        if (!result.items.length && offset)
          return move(Math.max(0, offset - limit));
        set(result);
      })
      .catch((e) => {
        if (!controller.signal.aborted) fail(e.message);
      });
    return () => controller.abort();
  }, [path, limit, offset, sort, filters, rev]);
  function action(
    title,
    url,
    fields = "",
    values = {},
    method = "POST",
    fixed = {},
    note = "",
    confirm,
    read = false,
  ) {
    tell("");
    edit({ title, url, fields, values, method, fixed, note, confirm, read });
  }
  function ask(row = {}) {
    action("Запросить роль", "/role-requests", pages.mine.fields, {
      project_id: pid,
      ...row,
    });
  }
  function grant(row = {}) {
    action(
      "Выдать роль",
      "/role-assignments",
      pages.assign.fields,
      row,
      "POST",
      { project_id: pid },
    );
  }
  function create() {
    if (id === "mine") return ask({ project_id: "" });
    if (id === "assign") return grant();
    action(p.create, path, p.fields, { project_id: pid });
  }
  async function documentText(r, write = false) {
    const url = "/documents/" + r.document_id + "/content";
    try {
      const result = write ? { content: "" } : await api(url);
      action(
        (r.document_name || r.name || "Документ") + " №" + r.document_id,
        url,
        "content",
        result,
        "PUT",
        {},
        write ? "Новый текст полностью заменит текущий." : "",
        "Сохранить",
        r.operation === "read" &&
          !superuser &&
          !data.items.some(
            (x) => x.document_id === r.document_id && x.operation === "edit",
          ),
      );
    } catch (e) {
      tell(e.message);
    }
  }
  function actions(r) {
    const n = r[p.cols[0]],
      base =
        {
          docs: "/documents",
          roles: "/roles",
          permissions: "/permissions",
          assign: "/role-assignments",
        }[id] || path;
    const url = base + "/" + n;
    const del = (label = "Удалить", fields = "") => (
      <button
        className="red"
        onClick={() =>
          action(
            label,
            url,
            fields,
            {},
            "DELETE",
            {},
            (id === "assign"
              ? r.full_name + " · " + r.role_name
              : id === "permissions"
                ? r.document_name + " · " + words[r.operation_name]
                : r.full_name || r.name || p.title) +
              " №" +
              n +
              ". " +
              (label === "Удалить"
                ? "Связанные записи могут быть удалены. "
                : "") +
              "Подтвердите действие.",
          )
        }
      >
        {label}
      </button>
    );
    const rename = (
      <button
        onClick={() =>
          action(
            "Изменить",
            url,
            p.fields,
            r,
            id === "roles" ? "PUT" : "PATCH",
            {},
            "",
            "Сохранить",
          )
        }
      >
        Изменить
      </button>
    );
    switch (id) {
      case "projects":
        return (
          <>
            <button onClick={() => choose(r)}>Открыть</button>
            {global && (
              <>
                {rename}
                {del()}
              </>
            )}
          </>
        );
      case "employees":
        return (
          <>
            {project && (
              <button
                onClick={() =>
                  action(
                    "Добавить в проект",
                    "/projects/" + pid + "/members",
                    "employee_id",
                    r,
                    "POST",
                    {},
                    project.name,
                  )
                }
              >
                В проект
              </button>
            )}
            {rename}
            {del()}
          </>
        );
      case "members":
        return (
          <>
            <button onClick={() => grant(r)}>Выдать роль</button>
            {global && (
              <button
                onClick={() =>
                  action(
                    "Назначить администратора",
                    "/admin-assignments",
                    pages.admins.fields,
                    r,
                  )
                }
              >
                Назначить администратором
              </button>
            )}
            {del("Исключить")}
          </>
        );
      case "admins":
        return (
          (superuser || r.admin_role === "project_admin") && del("Отозвать")
        );
      case "assign":
        return del("Отозвать", "basis");
      case "permissions":
        return del();
      case "roles":
        return (
          <>
            <button onClick={() => grant(r)}>Выдать</button>
            <button onClick={() => ask(r)}>Запросить</button>
            {rename}
            {del()}
          </>
        );
      case "access":
        return (
          <button
            onClick={() =>
              documentText(
                r,
                r.operation === "edit" &&
                  !superuser &&
                  !data.items.some(
                    (x) => x.document_id === n && x.operation === "read",
                  ),
              )
            }
          >
            {r.operation === "edit" ? "Редактировать" : "Читать"}
          </button>
        );
      case "docs":
        return (
          <>
            <button onClick={() => documentText(r)}>Открыть</button>
            {rename}
            {del()}
          </>
        );
    }
  }
  const isRequest = id === "requests" || id === "mine";
  const [request, openRequest] = state(null);
  function cell(r, k) {
    const named = (name, number) => (
      <div className="named">
        {name}
        <small>{number}</small>
      </div>
    );
    switch (k) {
      case "recipient":
        return named(r.full_name || "Сотрудник удалён", "№" + r.employee_id);
      case "author":
        return named(r.actor_full_name || "Сотрудник удалён", "№" + r.actor_employee_id);
      case "project_name":
        return r.project_name ?? (r.project_id ? "№" + r.project_id : "Вся организация");
      case "source_request_id":
        return r[k] ? "№" + r[k] : "Прямая выдача";
      case "month_start":
        return new Date(r[k]).toLocaleDateString("ru-RU", {month:"long", year:"numeric", timeZone:"UTC"});
      case "review_seconds":
      case "average_seconds":
        if (r[k] == null) return "—";
        return Math.floor(r[k]/3600) + " ч " + Math.floor(r[k]%3600/60) + " мин " + Math.floor(r[k]%60) + " с";
      case "applicant":
        return named(
          r.full_name,
          "Участник №" + r.member_id + " · Сотрудник №" + r.employee_id,
        );
      case "requestedRole":
        return named(r.role_name, "№" + r.role_id);
      case "projectInfo":
        return named(r.project_name, "№" + r.project_id);
      case "documentInfo":
        return named(r.document_name, "№" + r.document_id);
      case "operationInfo":
        return named(
          words[r.operation_name] || r.operation_name,
          "№" + r.operation_id,
        );
      case "permission_ids":
        return r.permissions?.length ? (
          <details>
            <summary>Разрешения ({r.permissions.length})</summary>
            {r.permissions.map((v) => (
              <p key={v.permission_id}>
                №{v.permission_id} · {v.document_name} (№{v.document_id}) ·{" "}
                {words[v.operation_name]}
              </p>
            ))}
          </details>
        ) : (
          "Нет разрешений"
        );
      case "status":
        return <b className={r.status}>{words[r.status]}</b>;
      case "request_id":
        if (!isRequest) return r[k];
        return (
          <button className="review" onClick={() => openRequest(r)}>
            №{r.request_id} ·{" "}
            {id === "requests" && r.status === "pending"
              ? "Рассмотреть"
              : "Подробнее"}
          </button>
        );
      case "name":
        if (id === "projects")
          return <button onClick={() => choose(r)}>{r.name}</button>;
        if (id === "docs")
          return <button onClick={() => documentText(r)}>{r.name}</button>;
        break;
    }
    return display(id === "ops" ? "operation" : k, r[k]);
  }
  const actionable =
    !isRequest && !path.includes("/reports/") && !["mine", "usage", "history", "report", "ops"].includes(id);
  return (
    <>
      <header>
        <h1>{p.title}</h1>
        {p.create && (id !== "projects" || global) && (
          <button className="primary" onClick={create}>
            <Plus />
            {p.create}
          </button>
        )}
      </header>
      {id === "monthly" && <p>Сводка на момент последнего пересчёта. Решения учтены в месяце рассмотрения.</p>}
      {id === "slow" && <p>Заявки, которые рассматривали дольше среднего по проекту за выбранный период.</p>}
      {id === "roleHistory" && <p>История сохранившихся ролей проекта.</p>}
      <form
        className="tools"
        onSubmit={(e) => {
          e.preventDefault();
          move(0);
          apply(
            Object.fromEntries(
              Object.entries(inputs)
                .filter(([, v]) => v)
                .map(([k, v]) => [
                  k,
                  ["from", "to"].includes(k) ? new Date(v).toISOString() : v,
                ]),
            ),
          );
        }}
      >
        {p.filters.map((k) => (
          <Field
            key={k}
            k={k}
            filter
            value={inputs[k]}
            change={(v) => type({ ...inputs, [k]: v })}
          />
        ))}
        {!!p.filters.length && <button>Применить</button>}
        {!!Object.keys(filters).length && (
          <button
            type="button"
            onClick={() => {
              type({});
              apply({});
              move(0);
            }}
          >
            Сбросить
          </button>
        )}
        {sort && (
          <label>
            Сортировка
            <select
              value={sort}
              onChange={(e) => {
                move(0);
                order(e.target.value);
              }}
            >
              {p.sort.map((s) => (
                <option key={s} value={s}>
                  {s.includes("_at")
                    ? s.startsWith("-")
                      ? "Сначала новые"
                      : "Сначала старые"
                    : s === "-accessible_documents"
                      ? "Больше документов"
                      : s === "-document_id"
                        ? "№ документа ↓"
                        : labels[s]}
                </option>
              ))}
            </select>
          </label>
        )}
        <button
          type="button"
          aria-label="Обновить"
          title="Обновить"
          onClick={load}
        >
          <RefreshCw />
        </button>
      </form>
      {notice && <p role="status">{notice}</p>}
      {err ? (
        <p role="alert">
          {err} <button onClick={load}>Повторить</button>
        </p>
      ) : !data ? (
        <p>Загрузка…</p>
      ) : !data.items.length ? (
        <p>
          Нет записей{Object.keys(filters).length ? " по этим условиям" : ""}
        </p>
      ) : (
        <>
          <div className="table">
            <table>
              <thead>
                <tr>
                  {p.cols.map((k) => (
                    <th key={k}>
                      {k === "permission_ids" ? "Разрешения" : labels[k]}
                    </th>
                  ))}
                  {actionable && <th>Действия</th>}
                </tr>
              </thead>
              <tbody>
                {data.items.map((row, i) => (
                  <tr
                    key={i}
                    className={isRequest ? "requestRow" : undefined}
                    onClick={
                      isRequest
                        ? (e) => {
                            if (!e.target.closest("button")) openRequest(row);
                          }
                        : undefined
                    }
                  >
                    {p.cols.map((k) => (
                      <td key={k}>{cell(row, k)}</td>
                    ))}
                    {actionable && <td>{actions(row)}</td>}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <footer>
            <span>
              {offset + 1}–{offset + data.items.length}
              {data.total != null
                ? " из " + data.total.toLocaleString("ru-RU")
                : ""}
            </span>
            <label>
              Строк
              <select
                value={limit}
                onChange={(e) => {
                  size(+e.target.value);
                  move(0);
                }}
              >
                {[10, 25, 50, 100].map((n) => (
                  <option key={n}>{n}</option>
                ))}
              </select>
            </label>
            <button
              disabled={!offset}
              aria-label="Назад"
              onClick={() => move(offset - limit)}
            >
              <ChevronLeft />
            </button>
            <form
              onSubmit={(e) => {
                e.preventDefault();
                move((e.target.page.value - 1) * limit);
              }}
            >
              <label>
                Страница
                <input
                  name="page"
                  key={offset}
                  type="number"
                  min="1"
                  required
                  max={data.total ? Math.ceil(data.total / limit) : undefined}
                  defaultValue={offset / limit + 1}
                />
              </label>
            </form>
            <button
              aria-label="Далее"
              disabled={
                data.total != null
                  ? offset + limit >= data.total
                  : data.items.length < limit
              }
              onClick={() => move(offset + limit)}
            >
              <ChevronRight />
            </button>
          </footer>
        </>
      )}
      {request && (
        <Request
          row={request}
          manage={id === "requests"}
          close={() => openRequest(null)}
          done={(decision) => {
            openRequest(null);
            tell(
              "Заявка №" +
                request.request_id +
                {
                  approved: " одобрена. Роль выдана.",
                  rejected: " отклонена.",
                  edited: " обновлена.",
                  cancelled: " отменена.",
                }[decision],
            );
            load();
          }}
        />
      )}
      {modal && (
        <Editor
          project={project}
          global={global}
          superuser={superuser}
          spec={modal}
          close={() => edit(null)}
          done={() => {
            edit(null);
            tell("Изменения сохранены");
            if (id === "projects") {
              api("/projects?limit=1")
                .then((r) => update(r.items[0]))
                .catch((e) => fail(e.message));
            }
            load();
          }}
        />
      )}
    </>
  );
}
