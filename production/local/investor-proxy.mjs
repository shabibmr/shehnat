// Local only: serves the Investor web app and the backend from one origin (the backend sends no CORS headers).
import http from 'node:http';
import net from 'node:net';
const api=58080,app=55175,port=55174;
const target=url=>url.startsWith('/api/')||url.startsWith('/health/')?api:app;
const server=http.createServer((req,res)=>{
 const upstream=http.request({host:'127.0.0.1',port:target(req.url),path:req.url,method:req.method,headers:req.headers},r=>{res.writeHead(r.statusCode,r.headers);r.pipe(res)});
 upstream.on('error',()=>{if(!res.headersSent)res.writeHead(502);res.end('Upstream unavailable')});
 req.pipe(upstream);
});
server.on('upgrade',(req,socket,head)=>{
 const upstream=net.connect(app,'127.0.0.1',()=>{
  upstream.write(req.method+' '+req.url+' HTTP/1.1\r\n'+Object.entries(req.headers).map(([k,v])=>k+': '+v).join('\r\n')+'\r\n\r\n');
  upstream.write(head);socket.pipe(upstream).pipe(socket);
 });
 upstream.on('error',()=>socket.destroy());socket.on('error',()=>upstream.destroy());
});
server.listen(port,'127.0.0.1',()=>console.log('Investor app: http://127.0.0.1:'+port));
