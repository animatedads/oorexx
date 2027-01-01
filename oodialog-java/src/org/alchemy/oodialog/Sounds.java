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
    private final Map<Clip,String> sounding=new LinkedHashMap<>();

    /** a WAV file as a data URL; its length in milliseconds, or "0" if it cannot be played */
    synchronized String load(String name,String url){
        sounds.remove(name);
        try(AudioInputStream in=AudioSystem.getAudioInputStream(new ByteArrayInputStream(Base64.getDecoder().decode(url.substring(url.indexOf(',')+1))))){
            AudioFormat f=in.getFormat();byte[] data=in.readAllBytes();long frames=data.length/Math.max(1,f.getFrameSize());
            if(frames<1||f.getFrameRate()<=0)return "0";
            sounds.put(name,new Sound(f,data));return Long.toString(Math.max(1,Math.round(frames*1000.0/f.getFrameRate())));
        }catch(Exception e){return "0";}
    }
    synchronized String play(String name,double volume,double pan,boolean loop){
        Sound s=sounds.get(name);if(s==null)return "0";Clip clip=null;
        try{
            clip=(Clip)AudioSystem.getLine(new DataLine.Info(Clip.class,s.format));clip.open(s.format,s.data,0,s.data.length);
            if(clip.isControlSupported(FloatControl.Type.MASTER_GAIN)){
                FloatControl g=(FloatControl)clip.getControl(FloatControl.Type.MASTER_GAIN);double v=Math.max(0,Math.min(1,volume));
                g.setValue((float)Math.max(g.getMinimum(),Math.min(g.getMaximum(),v<=0?g.getMinimum():20*Math.log10(v))));
            }
            if(pan!=0)for(FloatControl.Type t:new FloatControl.Type[]{FloatControl.Type.PAN,FloatControl.Type.BALANCE})
                if(clip.isControlSupported(t)){((FloatControl)clip.getControl(t)).setValue((float)Math.max(-1,Math.min(1,pan)));break;}
            final Clip c=clip;
            // a sound that ends gives its line back; not on the sound system's own thread, which close() may wait for
            clip.addLineListener(e->{if(e.getType()==LineEvent.Type.STOP){boolean mine;synchronized(this){mine=sounding.remove(c)!=null;}if(mine)closeLater(c);}});
            sounding.put(clip,name);if(loop)clip.loop(Clip.LOOP_CONTINUOUSLY);else clip.start();return "1";
        }catch(LineUnavailableException|IllegalArgumentException|IllegalStateException|SecurityException e){if(clip!=null){sounding.remove(clip);closeLater(clip);}return "0";}
    }
    private static void closeLater(Clip c){Thread t=new Thread(()->{try{c.close();}catch(RuntimeException ignored){}},"ooDialog sound end");t.setDaemon(true);t.start();}
    /** ends every sound of that name; "" ends them all */
    synchronized String stop(String name){
        for(Clip c:new ArrayList<>(sounding.keySet()))if(name.isEmpty()||name.equals(sounding.get(c))){sounding.remove(c);closeLater(c);}
        return "1";
    }
    synchronized String count(String name){return Long.toString(sounding.values().stream().filter(name::equals).count());}
}
