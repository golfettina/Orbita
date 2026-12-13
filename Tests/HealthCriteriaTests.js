const assert=require('node:assert/strict')
const fs=require('node:fs'),vm=require('node:vm')
const ctx=vm.createContext({num:(n,k)=>Number(n).toFixed(k)})
vm.runInContext(fs.readFileSync('Web/health-criteria.js','utf8'),ctx)
const make=vm.runInContext('healthBreakdown',ctx)
const sample={cpu:85,ram:88,pressure:'warn',disks:[{used_percent:93}],temperature:85,io:150,batteries:[{capacity:78,cycle_count:200,health:'Normal'}],uptime:15*86400}
const points=rows=>JSON.parse(JSON.stringify(rows.map(r=>r[1])))
assert.deepEqual(points(make(sample,27)),[15,12.5,5,10,15,10,2,3])
assert.equal(make(sample,28),null)
assert.equal(make({...sample,cpu:undefined},27),null)
const idle={cpu:50,ram:70,pressure:'normal',disks:[{used_percent:80}],temperature:65,io:50,batteries:[{capacity:80,cycle_count:1000,health:'Normal'}],uptime:7*86400}
assert.deepEqual(points(make(idle,100)),[0,0,0,0,0,0,0,0])
const failing={...idle,disks:[{used_percent:80},{used_percent:5,smart_status:'failing'}],temperature:85,io:150,batteries:[{capacity:98,cycle_count:200,health:'Service Recommended'}],uptime:15*86400}
assert.deepEqual(points(make(failing,11)),[0,0,0,0,56,15,10,5,3])
console.log('OK · weights, threshold boundaries, SMART cap, live-score mismatch guard')
