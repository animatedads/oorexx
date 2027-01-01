package org.alchemy.oodialog;
import javax.sound.sampled.*;
import java.io.ByteArrayInputStream;
import java.util.*;

/** Sound for ooDialog's Play() (layer v0.44.0), by Java's own sound system: the calls soundLoad, soundPlay, soundStop and
    soundCount, with the answers of the page.  Where the machine has no sound device soundPlay answers "0", so that Play()
    says 1, failure, as Windows does (dev32).
    Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  1 Jan 2027.  CPL 1.0. */
final class Sounds {
    private record Sound(AudioFormat format,byte[] data){}
    private final Map<String,Sound> sounds=new HashMap<>();
    private final Set<Playing> sounding=new LinkedHashSet<>();

    /** a WAV file as a data URL; its length in milliseconds, or "0" if it cannot be played */
    synchronized String load(String name,String url){
        sounds.remove(name);
        try(AudioInputStream in=AudioSystem.getAudioInputStream(new ByteArrayInputStream(Base64.getDecoder().decode(url.substring(url.indexOf(',')+1))))){
            AudioFormat f=in.getFormat();byte[] data=in.readAllBytes();long frames=data.length/Math.max(1,f.getFrameSize());
            if(frames<1||f.getFrameRate()<=0)return "0";
            sounds.put(name,new Sound(f,data));return Long.toString(Math.max(1,Math.round(frames*1000.0/f.getFrameRate())));
        }catch(Exception e){return "0";}
    }
    /** One sounding sound: a line of its own, fed by a thread of its own.  Not a Clip: closing one that is not looping while
        it sounds holds Java's whole sound system for two seconds (measured, Java 21), and the next sound with it. */
    private final class Playing implements Runnable {
        final String name;final Sound sound;final boolean loop;final SourceDataLine line;volatile boolean ended;
        Playing(String name,Sound sound,double volume,double pan,boolean loop)throws LineUnavailableException{
            this.name=name;this.sound=sound;this.loop=loop;AudioFormat f=sound.format;
            line=(SourceDataLine)AudioSystem.getLine(new DataLine.Info(SourceDataLine.class,f));
            line.open(f,Math.max(1,(int)(f.getFrameRate()/10))*f.getFrameSize());              // a tenth of a second ahead
            if(line.isControlSupported(FloatControl.Type.MASTER_GAIN)){
                FloatControl g=(FloatControl)line.getControl(FloatControl.Type.MASTER_GAIN);double v=Math.max(0,Math.min(1,volume));
                g.setValue((float)Math.max(g.getMinimum(),Math.min(g.getMaximum(),v<=0?g.getMinimum():20*Math.log10(v))));
            }
            if(pan!=0)for(FloatControl.Type t:new FloatControl.Type[]{FloatControl.Type.PAN,FloatControl.Type.BALANCE})
                if(line.isControlSupported(t)){((FloatControl)line.getControl(t)).setValue((float)Math.max(-1,Math.min(1,pan)));break;}
            line.start();
        }
        @Override public void run(){
            long began=System.nanoTime();int frame=sound.format.getFrameSize(),whole=sound.data.length/frame*frame,piece=Math.max(1,(int)(sound.format.getFrameRate()/50))*frame;
            try{
                do for(int at=0;at<whole&&!ended;at+=piece)line.write(sound.data,at,Math.min(piece,whole-at));while(loop&&!ended);
                long until=began+(long)(whole/frame*1e9/sound.format.getFrameRate())+150_000_000L;     // the end is still in the line
                while(!ended&&System.nanoTime()<until)Thread.sleep(10);
            }catch(InterruptedException|RuntimeException ignored){
            }finally{synchronized(Sounds.this){sounding.remove(this);}try{line.stop();line.flush();line.close();}catch(RuntimeException ignored){}}
        }
    }
    synchronized String play(String name,double volume,double pan,boolean loop){
        Sound s=sounds.get(name);if(s==null)return "0";
        try{
            Playing p=new Playing(name,s,volume,pan,loop);sounding.add(p);
            Thread t=new Thread(p,"ooDialog sound");t.setDaemon(true);t.start();return "1";
        }catch(LineUnavailableException|IllegalArgumentException|IllegalStateException|SecurityException e){return "0";}
    }
    /** ends every sound of that name; "" ends them all */
    synchronized String stop(String name){
        for(Playing p:new ArrayList<>(sounding))if(name.isEmpty()||name.equals(p.name)){p.ended=true;sounding.remove(p);}
        return "1";
    }
    synchronized String count(String name){return Long.toString(sounding.stream().filter(p->name.equals(p.name)).count());}
}
