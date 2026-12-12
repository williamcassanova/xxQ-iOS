import os, sys, time, socket, socketserver, select, threading, subprocess, signal
from pathlib import Path
from PIL import Image, ImageChops
base=Path('/mnt/jitserver')
runtime=Path('/mnt/jit-runtime')
port=int(sys.argv[1])
class Bridge(socketserver.BaseRequestHandler):
    def handle(self):
        with socket.create_connection(('127.0.0.1',port),timeout=5) as remote:
            remote.settimeout(None)
            pair={self.request:remote,remote:self.request}
            try:
                while True:
                    ready,_,_=select.select(list(pair),[],[],120)
                    if not ready: continue
                    for s in ready:
                        data=s.recv(65536)
                        if not data:return
                        pair[s].sendall(data)
            except OSError: return
class Server(socketserver.ThreadingUnixStreamServer):
    daemon_threads=True
def run(*cmd, **kw): return subprocess.run(cmd, check=True, **kw)
def click(x,y):run('xdotool','mousemove',str(x),str(y),'click','1')
def shot():
    path=runtime/'screen.png'
    run('import','-window','root',str(path),stdout=subprocess.DEVNULL)
    with Image.open(path) as im: return im.convert('RGB')
def mask(im, box):
    return im.crop(box).convert('L').point(lambda p:255 if p>125 else 0)
ref=Image.open(Path('/mnt/xxq/assets/ui-reference.png')).convert('RGB')
def similarity(im, box, reference_box=None):
    a=mask(im,box); b=mask(ref,reference_box or box)
    diff=ImageChops.difference(a,b).histogram()[255]
    count=max(1,b.histogram()[255]+a.histogram()[255])
    return 1-diff/count
# Only generic ARMSX2 label and JITserver interface text are matched; no device-specific IDs.
app_box=(8,211,88,226)
script_box=(519,69,592,83)
button_box=(85,329,203,343)
def attached(im):
    return any(g>100 and g>r*1.3 and g>b*1.2 for r,g,b in im.crop((187,15,194,23)).getdata())
def await_ui(predicate, seconds):
    end=time.monotonic()+seconds
    while time.monotonic()<end:
        if gui.poll() is not None: raise RuntimeError('JITserver berhenti.')
        im=shot()
        if predicate(im):return im
        time.sleep(.7)
    return None
def interrupt(*_):raise KeyboardInterrupt
signal.signal(signal.SIGTERM,interrupt)
server=None
xvfb=gui=None
try:
    server=Server('/run/usbmuxd',Bridge)
    os.chmod('/run/usbmuxd',0o600)
    threading.Thread(target=server.serve_forever,daemon=True).start()
    display=next((n for n in range(90,100) if not Path(f'/tmp/.X11-unix/X{n}').exists() and not Path(f'/tmp/.X{n}-lock').exists()),None)
    if display is None: raise RuntimeError('Display virtual penuh.')
    os.environ.update(DISPLAY=f':{display}',LIBGL_ALWAYS_SOFTWARE='1',USBMUXD_SOCKET_ADDRESS='UNIX:/run/usbmuxd')
    with open(runtime/'xvfb.log','w') as log:
        xvfb=subprocess.Popen(['Xvfb',f':{display}','-screen','0','1024x768x24','-nolisten','tcp'],stdout=log,stderr=log)
    time.sleep(2)
    with open(runtime/'jitserver.log','w') as log:
        gui=subprocess.Popen([str(base/'squashfs-root/AppRun')],cwd=base/'squashfs-root',stdout=log,stderr=log)
    window=''
    for _ in range(20):
        p=subprocess.run(['xdotool','search','--onlyvisible','--name','JITserver'],capture_output=True,text=True)
        if p.returncode==0 and p.stdout.strip():
            window=p.stdout.splitlines()[0];break
        time.sleep(.5)
    if not window:raise RuntimeError('Jendela JITserver tidak muncul.')
    run('xdotool','windowfocus',window)
    click(126,20)
    if await_ui(lambda im:similarity(im,app_box)>.85,20) is None:
        raise RuntimeError('ARMSX2 tidak ditemukan pada posisi yang terverifikasi. Tidak ada aplikasi lain yang dijalankan.')
    click(55,220)
    im=await_ui(lambda im:similarity(im,script_box)>.88,8)
    if im is None:raise RuntimeError('Alternate.js belum terpilih. Aktivasi dibatalkan.')
    # Find the known Enable JIT via Script button without assuming other apps count.
    options=[(similarity(im,(85,y,203,y+14),button_box),y) for y in range(248,610)]
    score,y=max(options)
    if score<.88:raise RuntimeError('Tombol Enable JIT via Script tidak terverifikasi.')
    click(143,y+7)
    print('Menunggu persiapan JIT dan pelepasan debugger. USB jangan dicabut dulu.')
    done_ref=Image.open(Path('/mnt/xxq/assets/detach-reference.png')).convert('RGB')
    def find_log_line(im, y_ref, width):
        target=mask(done_ref,(522,y_ref,522+width,y_ref+13))
        count=target.histogram()[255]
        if count<20:return False
        for yy in range(140,316):
            actual=mask(im,(522,yy,522+width,yy+13))
            diff=ImageChops.difference(actual,target).histogram()[255]
            if 1-diff/max(1,count+actual.histogram()[255])>.94:return True
        return False
    def detached(im):
        return not attached(im) and find_log_line(im,279,158) and find_log_line(im,309,132)
    if not detached(done_ref):raise RuntimeError('Template konfirmasi detach tidak valid.')
    if await_ui(detached,90) is None:raise RuntimeError('Detach belum terverifikasi. Jangan cabut USB; cek screenshot dan log JITserver.')
    print('Detach OK. Script selesai. Cek indikator JIT di ARMSX2.')
    print('Jika JIT aktif, USB boleh dicabut. Jangan force close ARMSX2.')
except KeyboardInterrupt:
    print('Sesi JITserver dihentikan.')
except Exception as exc:
    print('Gagal:',exc)
    print('Log dan screenshot:',runtime)
    sys.exit(1)
finally:
    for p in (gui,xvfb):
        if p is not None and p.poll() is None:
            p.terminate()
            try:p.wait(timeout=3)
            except subprocess.TimeoutExpired:p.kill()
    if server:
        server.shutdown();server.server_close()
