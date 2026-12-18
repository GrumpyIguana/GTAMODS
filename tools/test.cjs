const fs=require("node:fs"),vm=require("node:vm");
const ctx=vm.createContext({crypto:require("node:crypto").webcrypto,TextDecoder,TextEncoder,console,performance,wasm:fs.readFileSync("pg.wasm")});
vm.runInContext(fs.readFileSync("pg.js","utf8").replace("o(o.s=3)","this.pg=o(0)"), ctx);
vm.runInContext("pg.initSync({module:wasm})",ctx);
function run(code){
 ctx.input=code;
 try { console.log(vm.runInContext("pg.run_script(input,false,false,undefined)",ctx,{timeout:4500})); }
 catch(err){ console.error(err.stack||String(err));process.exitCode=1; }
}
if(process.argv.length<3)run('let a=0.3; [a.sin(),cos(a),a.sqrt()]');
else run(process.argv.slice(2).map(x=>fs.readFileSync(x,"utf8")).join("\n"));


