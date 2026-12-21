const assert=require('node:assert/strict')
const fs=require('node:fs'),vm=require('node:vm')
const calls=[]
const ctx=vm.createContext({localStorage:{getItem(){return null}},pending:new Set(),cache:{disk:[{}]},main:{querySelectorAll(){return[]}},$(){return null},syncDiskHistoryControls(){},closeMenu(){},list(...a){calls.push(['loading',...a])},mac(...a){calls.push(a)}})
vm.runInContext(fs.readFileSync('Web/sections.js','utf8'),ctx)
vm.runInContext('goDisk(2);goDisk(8);pending.delete("disk");goDisk(-10);pending.delete("disk");goDisk(-3)',ctx)
assert.deepEqual(JSON.parse(JSON.stringify(calls)),[['list','disk',[2]],['list','disk',[-10]],['loading','disk',true,[-3]]])
console.log('OK · drill down and breadcrumbs retain view; only refresh reopens loader')
