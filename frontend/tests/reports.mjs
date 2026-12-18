import {chromium} from 'playwright'
import fs from 'node:fs'
const users=JSON.parse(fs.readFileSync('.stress/access-control-realm.json')).users
const b=await chromium.launch({channel:'msedge'})
try{
for(const u of users){
const p=await b.newPage()
p.setDefaultTimeout(25000)
let authorization
p.on('request',r=>{if(r.url().includes('/api/'))authorization=r.headers().authorization})
p.on('pageerror',e=>console.log(e.message.slice(0,100)))
await p.goto('http://127.0.0.1:5174/')
await p.getByText('Войти через Keycloak').click()
await p.locator('#username').fill(u.username)
await p.locator('#password').fill(u.credentials[0].value)
await p.locator('#kc-login').click()
await p.locator('aside').waitFor().catch(async()=>{throw Error((await p.locator('body').innerText()).slice(0,160))})
console.log(u.username,await p.locator('h1').innerText(),await p.locator('nav').count())
async function api(path,data,status=200){
const r=await p.request.fetch('http://127.0.0.1:8111/'+path,{method:data?'POST':'GET',headers:{authorization},data})
if(r.status()!==status)throw Error(path+' '+r.status()+' '+(await r.text()).slice(0,130))
return r.json()}

const global=['system','super'].includes(u.username), employee=u.username==='employee'
for(const k of ['history','current','pending','monthly','slow']){
 const path='projects/1/reports/roles/'+k+'?limit=2'
 const first=await api(path,null,employee?403:200)
 if(!employee && first.total>2){
   const next=await api(path+'&offset=2')
   if(next.offset!==2 || next.total!==first.total || JSON.stringify(first.items)===JSON.stringify(next.items)) throw Error(path)
 }
 if(!employee && k==='history'){
   const grants=await api(path+'&action=grant&from=2000-01-01T00:00:00Z')
   if(grants.items.some(row=>row.action!=='grant'))throw Error('action')
 }
 if(u.username==='project') await api(path.replace('/1/','/2/'),null,403)
}
await api('reports/admin-monthly',null,global?200:403)
await api('admin-assignments/history',null,global?200:403)
const nav=await p.locator('aside').innerText()
if(nav.includes('Аудит ролей')===employee||nav.includes('Аудит администраторов')!==global) throw Error(nav)
for(const name of [...(employee?[]:['Аудит ролей','Действующие роли','Очередь заявок','Дольше среднего','Заявки по месяцам']),...(global?['Полномочия по месяцам','Аудит администраторов']:[])]){
 await p.getByRole('button',{name,exact:true}).click()
 await p.locator('tbody, [role=alert], section p:text("Нет записей")').first().waitFor()
 if(await p.locator('[role=alert]').count())throw Error(name)
 console.log(name,await p.locator('tbody tr').count())
}
await p.close()
}
}finally{await b.close()}
