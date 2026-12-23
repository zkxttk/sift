import chromium from '../.test-run/node_modules/@sparticuz/chromium/build/index.js'
import {chromium as pw} from '../.test-run/node_modules/playwright/index.mjs'
const browser=await pw.launch({args:chromium.args,executablePath:await chromium.executablePath(),headless:true})
try{
const p=await browser.newPage({viewport:{width:1360,height:820}})
p.on('pageerror',e=>console.log('ERROR',e.message))
p.on('response',r=>{if(r.status()>=400&&r.status()!==401)console.log(r.status(),r.url())})
p.setDefaultTimeout(8000)
const go=async path=>p.goto('http://127.0.0.1:18089/#/'+path)
await go('register')
const input=p.locator('section input')
await input.first().waitFor()
for(const [i,x] of ['browserUser','Tester','Web','Test','005',process.env.SIFT_ADMIN_PASSWORD].entries())await input.nth(i).fill(x)
await p.getByRole('button',{name:'创建账号'}).click()
await p.waitForURL('**/#/login')
await input.first().fill('browserUser')
await input.last().fill(process.env.SIFT_ADMIN_PASSWORD)
await p.locator('section button[type=submit]').click()
await p.waitForURL('**/#/problems')
await p.getByText('A+B',{exact:true}).first().click()
await p.locator('textarea').first().fill('public class Main {}')
await p.getByText('提交评测').click()
await p.getByText('排队中',{exact:true}).waitFor()
console.log('PASS browser register, login, problem, submission')
const me=await p.evaluate(async()=> (await (await fetch('/api/v1/me')).json()).data)
for(const path of ['teams','contests','stats/users/'+me.id,'messages','submissions','me']){
 await go(path);await p.waitForTimeout(500);console.log(path,await p.locator('section').innerText().then(x=>x.slice(0,20)))}
}finally{await browser.close()}
