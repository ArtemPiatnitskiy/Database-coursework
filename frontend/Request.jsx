import React, { useEffect, useRef, useState } from "react";
import { ChevronDown, X } from "lucide-react";
import { words } from "./pages";
import { api } from "./api";

function Related({ label, path, roles = false, children }) {
  const [offset, setOffset] = useState(null);
  const [page, setPage] = useState(null);
  const [error, setError] = useState("");
  const open = offset !== null;
  const limit = 10;
  function show(next) {
    setPage(null);
    setError("");
    setOffset(next);
  }
  useEffect(() => {
    if (offset === null) return;
    const controller = new AbortController();
    api(
      path + "&limit=" + limit + "&offset=" + offset,
      "GET",
      undefined,
      controller.signal,
    )
      .then((data) => {
        if (!controller.signal.aborted) setPage(data);
      })
      .catch((e) => {
        if (!controller.signal.aborted) setError(e.message);
      });
    return () => controller.abort();
  }, [offset, path]);
  return (
    <>
      <button
        className="inspectLink"
        aria-expanded={open}
        onClick={() => show(open ? null : 0)}
      >
        {children}
        <ChevronDown />
      </button>
      {open && (
        <section className="related" aria-label={label}>
          <strong>
            {label}
            {page && " (" + page.total + ")"}
          </strong>
          {error ? (
            <p role="alert">{error}</p>
          ) : !page ? (
            <p role="status">Загрузка…</p>
          ) : !page.items.length ? (
            <p>
              {roles
                ? "В этом проекте нет действующих ролей"
                : "У роли нет разрешений"}
            </p>
          ) : (
            <ul>
              {page.items.map((item) =>
                roles ? (
                  <li key={item.assignment_id}>
                    {item.role_name} · №{item.role_id}
                    <small>
                      Назначена{" "}
                      {new Date(item.assigned_at).toLocaleDateString("ru-RU")}
                    </small>
                  </li>
                ) : (
                  <li key={item.permission_id}>
                    {item.document_name} · №{item.document_id}
                    <small>
                      {words[item.operation_name] || item.operation_name} ·
                      Разрешение №{item.permission_id}
                    </small>
                  </li>
                ),
              )}
            </ul>
          )}
          {page?.total > limit && (
            <footer>
              <button disabled={!offset} onClick={() => show(offset - limit)}>
                Назад
              </button>
              {offset + 1}–{offset + page.items.length}
              <button
                disabled={offset + limit >= page.total}
                onClick={() => show(offset + limit)}
              >
                Далее
              </button>
            </footer>
          )}
        </section>
      )}
    </>
  );
}

export default function Request({ row: r, manage, close, done }) {
  const ref = useRef();
  const [comment, setComment] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  useEffect(() => {
    ref.current.showModal();
  }, []);
  const [mode, setMode] = useState("view");
  const [reason, setReason] = useState(r.reason ?? "");
  const ownPending = !manage && r.status === "pending";
  function changeMode(next) {
    setReason(r.reason ?? "");
    setError("");
    setMode(next);
  }
  async function saveOwnRequest() {
    if (busy) return;
    setBusy(true);
    try {
      const path = "/role-requests/" + r.request_id;
      if (mode === "cancel") {
        await api(path + "/cancel", "POST");
        done("cancelled");
      } else {
        await api(path, "PATCH", { reason: reason.trim() || null });
        done("edited");
      }
    } catch (e) {
      setError(e.message);
      setBusy(false);
    }
  }
  const review = manage && r.status === "pending";
  async function decide(decision) {
    if (busy) return;
    const note = comment.trim();
    if (decision === "rejected" && !note) {
      setError("Укажите причину отказа в комментарии.");
      ref.current.querySelector("textarea").focus();
      return;
    }
    setBusy(true);
    try {
      await api("/role-requests/" + r.request_id + "/decision", "POST", {
        decision,
        comment: note || null,
      });
      done(decision);
    } catch (e) {
      setError(e.message);
      setBusy(false);
    }
  }
  return (
    <dialog
      className="request"
      aria-labelledby="request-title"
      ref={ref}
      onCancel={(e) => (busy ? e.preventDefault() : close())}
    >
      <header>
        <h2 id="request-title">Заявка №{r.request_id}</h2>
        <button disabled={busy} onClick={close} aria-label="Закрыть">
          <X />
        </button>
      </header>
      <p>
        <b className={r.status}>{words[r.status]}</b> ·{" "}
        {new Date(r.submitted_at).toLocaleString("ru-RU")}
      </p>
      <dl>
        <dt>Проект</dt>
        <dd>
          {r.project_name} · №{r.project_id}
        </dd>
        <dt>Заявитель</dt>
        <dd>
          {manage ? (
            <Related
              roles
              label="Действующие роли в проекте"
              path={`/projects/${r.project_id}/role-assignments?employee_id=${r.employee_id}&active=true`}
            >
              {r.full_name}
            </Related>
          ) : (
            r.full_name
          )}
          <small>
            Участник №{r.member_id} · Сотрудник №{r.employee_id}
          </small>
        </dd>
        <dt>Роль</dt>
        <dd>
          {manage ? (
            <Related
              label="Разрешения роли"
              path={`/projects/${r.project_id}/permissions?role_id=${r.role_id}`}
            >
              {r.role_name} · №{r.role_id}
            </Related>
          ) : (
            <>
              {r.role_name} · №{r.role_id}
            </>
          )}
        </dd>
        <dt>Обоснование</dt>
        <dd>{r.reason || "Не указано"}</dd>
        {r.updated_at && (
          <>
            <dt>Изменена</dt>
            <dd>{new Date(r.updated_at).toLocaleString("ru-RU")}</dd>
          </>
        )}
        {r.cancelled_at && (
          <>
            <dt>Отменена</dt>
            <dd>{new Date(r.cancelled_at).toLocaleString("ru-RU")}</dd>
          </>
        )}
        {(r.status === "approved" || r.status === "rejected") && (
          <>
            <dt>Рассмотрел</dt>
            <dd>
              {r.decided_by_name || "—"}{" "}
              {r.decided_by_employee_id && "№" + r.decided_by_employee_id}
              <small>{new Date(r.decided_at).toLocaleString("ru-RU")}</small>
            </dd>
            <dt>Комментарий</dt>
            <dd>{r.comment || "Нет комментария"}</dd>
          </>
        )}
      </dl>
      {ownPending && mode === "edit" && (
        <label>
          Новое обоснование
          <textarea
            autoFocus
            rows={3}
            maxLength={2000}
            value={reason}
            disabled={busy}
            onChange={(e) => setReason(e.target.value)}
          />
          <span>Очистите поле, чтобы убрать обоснование. Место в очереди сохранится.</span>
        </label>
      )}
      {ownPending && mode === "cancel" && (
        <p role="alert">Отменить заявку? Она останется в истории. Для получения роли потребуется новая заявка.</p>
      )}
      {review && (
        <label>
          Комментарий к решению
          <textarea
            rows={3}
            value={comment}
            disabled={busy}
            maxLength={2000}
            onChange={(e) => {
              setComment(e.target.value);
              setError("");
            }}
          />
          <span>
            При отказе укажите причину. При одобрении сотрудник получит роль.
          </span>
        </label>
      )}
      {error && <p role="alert">{error}</p>}
      <footer>
        <button disabled={busy} onClick={mode === "view" ? close : () => changeMode("view")}>
          {mode !== "view" ? "Назад" : review ? "Отмена" : "Закрыть"}
        </button>
        {ownPending && mode === "view" && (
          <>
            <button className="red" onClick={() => changeMode("cancel")}>Отменить заявку</button>
            <button className="primary" onClick={() => changeMode("edit")}>Изменить обоснование</button>
          </>
        )}
        {ownPending && mode !== "view" && (
          <button
            className={mode === "cancel" ? "red" : "primary"}
            disabled={busy || (mode === "edit" && (reason.trim() || null) === r.reason)}
            onClick={saveOwnRequest}
          >
            {mode === "cancel" ? "Подтвердить отмену" : "Сохранить"}
          </button>
        )}
        {review && (
          <>
            <button
              className="red"
              disabled={busy}
              onClick={() => decide("rejected")}
            >
              Отклонить
            </button>
            <button
              className="primary"
              disabled={busy}
              onClick={() => decide("approved")}
            >
              Одобрить
            </button>
          </>
        )}
      </footer>
    </dialog>
  );
}
