import { createServer } from "vite";
process.env.API_URL = "http://127.0.0.1:8108";
const server = await createServer({ server: { port: 5188 } });
await server.listen();
import { chromium } from "playwright";
const b = await chromium.launch({ channel: "msedge" });
try {
  const p = await b.newPage();
  p.setDefaultTimeout(4500);
  p.on("pageerror", (e) => console.log(e.message));
  p.on("response", (r) => {
    if (r.url().includes("/api/"))
      console.log(r.status(), r.url().split("/api/")[1]);
  });
  let token = process.env.TOKEN;
  await p.route(/keycloak-js\.js/, (route) =>
    route.fulfill({
      contentType: "text/javascript",
      body:
        'export default class {token="' +
        token +
        '";tokenParsed={employee_id:' +
        (token === process.env.TOKEN ? 1 : 4) +
        "};async init(){return true}}",
    }),
  );
  const click = (name) =>
    p.getByRole("button", { name, exact: true }).first().click();
  const save = () => p.locator("dialog .primary").click();
  await p.goto("http://127.0.0.1:5188");
  await click("Сотрудники");
  await click("Далее");
  await click("Добавить сотрудника");
  await p.locator("dialog input").fill("Иван Петров");
  await save();
  await p.getByText("Иван Петров").waitFor();
  await click("Участники");
  await click("Добавить участника");
  await click("Выбрать из списка");
  for (let i = 0; i < 3; i++)
    await p.locator("dialog").getByText("Далее").click();
  await click("№35 · Иван Петров");
  await save();
  await p.getByText("Иван Петров").waitFor();
  await click("Документы");
  await click("Открыть");
  await p.locator("textarea").fill("Отчёт за неделю");
  await save();
  await p.locator("dialog").waitFor({ state: "hidden" });
  await click("Открыть");
  if ((await p.locator("textarea").inputValue()) !== "Отчёт за неделю")
    throw Error("content");
  await click("Отмена");
  for (const name of [
    "Участники",
    "Документы",
    "Разрешения",
    "Операции",
    "Роли",
    "Назначения",
    "Заявки проекта",
    "Использование ролей",
    "Администраторы",
    "Аудит администраторов",
    "Сводка проектов",
    "Мои документы",
  ]) {
    await click(name);
    await p
      .locator('table,section > p:not(:has-text("Загрузка"))')
      .first()
      .waitFor();
    if (await p.locator("[role=alert]").count()) throw Error(name);
  }
  token = process.env.PLAIN;
  await p.reload();
  await click("Мои заявки");
  await click("Запросить роль");
  for (const i of await p.locator("dialog input").all()) await i.fill("1");
  await save();
  await p.getByText("На рассмотрении", { exact: true }).last().waitFor();
  await p.locator("tbody .review").first().click();
  await click("Изменить обоснование");
  await p.locator("dialog textarea").fill("Для подготовки отчёта");
  await click("Сохранить");
  await p.locator('[role=status]').filter({hasText: "обновлена"}).waitFor();
  await p.locator("tbody .review").first().click();
  await p.getByText("Для подготовки отчёта", {exact: true}).last().waitFor();
  await click("Отменить заявку");
  await click("Подтвердить отмену");
  await p.locator("td .cancelled").waitFor();
  await p.locator("tbody .review").first().click();
  if (await p.locator("dialog .primary, dialog .red").count()) throw Error("Доступна правка отменённой заявки");
  await click("Закрыть");
  await click("Запросить роль");
  for (const i of await p.locator("dialog input").all()) await i.fill("1");
  await save();
  await p.locator("td .pending").waitFor();
  token = process.env.TOKEN;
  await p.reload();
  await click("Заявки проекта");
  await p.locator("tbody .review").first().click();
  await p
    .locator("dialog")
    .getByText(/Reader/)
    .waitFor();
  await click("Отклонить");
  await p.locator("dialog [role=alert]").waitFor();
  await p.locator("dialog textarea").fill("Доступ согласован");
  await p.locator("dialog .inspectLink").first().click();
  await p.getByText("В этом проекте нет действующих ролей").waitFor();
  await p.locator("dialog .inspectLink").last().click();
  await p.getByText("У роли нет разрешений").waitFor();
  if ((await p.locator("dialog textarea").inputValue()) !== "Доступ согласован")
    throw Error("Комментарий потерян");
  await click("Одобрить");
  await p.locator("td.approved,td .approved").waitFor();
  await p.locator("tbody .review").first().click();
  await p.locator("dialog .inspectLink").first().click();
  await p.locator(".related li").filter({ hasText: "Reader" }).waitFor();
} finally {
  await b.close();
  await server.close();
}
