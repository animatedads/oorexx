package org.alchemy.oodialog;
import javax.sound.sampled.*;
import java.io.ByteArrayInputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.*;

/** Sound for ooDialog's Play() (layer v0.44.0), by Java's own sound system: the calls soundLoad, soundPlay, soundStop and
    soundCount, with the answers of the page.  Where the machine has no sound device soundPlay answers "0", so that Play()
    says 1, failure, as Windows does (dev32).
    dev33: one thread adds up all that sounds on one open stereo line.  With a line for each sound, as dev32 had it, sounds
    were cut or lost and pan did nothing (recorded by lane game-mobile, REQ-00018667).  The way is that of GameMixer.java
    in oorexx_game_mobile, Claude (Opus 5.6), CPL 1.0; this is written anew for the page's calls and WAV formats.
    The line is opened by the first sound and given back after some seconds of silence.
    Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  1 Jan 2027.  Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
final class Sounds {
    private static final int RATE=44100,BLOCK=441,AHEAD=8,IDLE=500;            // blocks of 10 ms, 80 ms ahead, 5 s of silence
    private static final class Voice {String name;float[] sound;int at;float left,right;boolean loop;}
    private final Map<String,float[]> sounds=new HashMap<>();
    private final List<Voice> voices=new ArrayList<>();
    private SourceDataLine line;                                                // null while nothing has sounded for a while

    /** a WAV file as a data URL; its length in milliseconds, or "0" if it cannot be played */
    synchronized String load(String name,String url){
        sounds.remove(name);
        try(AudioInputStream in=AudioSystem.getAudioInputStream(new ByteArrayInputStream(Base64.getDecoder().decode(url.substring(url.indexOf(',')+1))))){
            AudioFormat f=in.getFormat();byte[] data=in.readAllBytes();int frames=data.length/Math.max(1,f.getFrameSize());
            if(frames<1||f.getSampleRate()<=0)return "0";
            sounds.put(name,stereo(f,data,frames));return Long.toString(Math.max(1,Math.round(frames*1000.0/f.getSampleRate())));
        }catch(Exception e){return "0";}
    }
    /** left, right, left, ... at the line's rate; a mono sound goes to both sides, channels after the second are left out */
    static float[] stereo(AudioFormat f,byte[] data,int frames){
        int ch=f.getChannels(),size=f.getSampleSizeInBits()/8,wanted=(int)Math.max(1,Math.round(frames*(double)RATE/f.getSampleRate()));
        ByteBuffer b=ByteBuffer.wrap(data).order(f.isBigEndian()?ByteOrder.BIG_ENDIAN:ByteOrder.LITTLE_ENDIAN);
        boolean real=f.getEncoding().equals(AudioFormat.Encoding.PCM_FLOAT),unsigned=f.getEncoding().equals(AudioFormat.Encoding.PCM_UNSIGNED);
        if(!real&&!unsigned&&!f.getEncoding().equals(AudioFormat.Encoding.PCM_SIGNED)||size<1||size>(real?8:4)||real&&size<4)throw new IllegalArgumentException(f.toString());
        float[] out=new float[wanted*2];
        for(int i=0;i<wanted;i++){
            double from=i*f.getSampleRate()/(double)RATE;int a=Math.min((int)from,frames-1),z=Math.min(a+1,frames-1);float part=(float)Math.min(1,from-a);
            for(int c=0;c<2;c++){int k=Math.min(c,ch-1);out[i*2+c]=sample(b,(a*ch+k)*size,size,real,unsigned)*(1-part)+sample(b,(z*ch+k)*size,size,real,unsigned)*part;}
        }
        return out;
    }
    private static float sample(ByteBuffer b,int at,int size,boolean real,boolean unsigned){
        if(real)return size==4?b.getFloat(at):(float)b.getDouble(at);
        float v=switch(size){
            case 1->unsigned?((b.get(at)&255)-128)/128f:b.get(at)/128f;
            case 2->b.getShort(at)/32768f;
            case 3->{boolean big=b.order()==ByteOrder.BIG_ENDIAN;yield ((b.get(at+(big?0:2))<<16)|(b.get(at+1)&255)<<8|(b.get(at+(big?2:0))&255))/8388608f;}
            default->b.getInt(at)/2147483648f;};
        return unsigned&&size>1?(v<0?v+1:v-1):v;
    }
    synchronized String play(String name,double volume,double pan,boolean loop){
        if(!sounds.containsKey(name)||!open())return "0";add(name,volume,pan,loop);return "1";
    }
    /** one more sound in the sum; by itself for the test, which needs no sound device */
    synchronized void add(String name,double volume,double pan,boolean loop){
        float[] s=sounds.get(name);
        Voice v=new Voice();v.name=name;v.sound=s;v.loop=loop;
        double level=Math.max(0,Math.min(1,volume)),side=Math.max(-1,Math.min(1,pan));
        v.left=(float)(level*Math.min(1,1-side));v.right=(float)(level*Math.min(1,1+side));
        voices.add(v);
    }
    private boolean open(){
        if(line!=null)return true;
        SourceDataLine l=null;
        try{
            AudioFormat f=new AudioFormat(RATE,16,2,true,false);l=AudioSystem.getSourceDataLine(f);l.open(f,BLOCK*4*AHEAD);l.start();
        }catch(LineUnavailableException|IllegalArgumentException|IllegalStateException|SecurityException e){if(l!=null)l.close();return false;}
        line=l;final SourceDataLine mine=l;Thread t=new Thread(()->mix(mine),"ooDialog sound");t.setDaemon(true);t.setPriority(Thread.MAX_PRIORITY);t.start();return true;
    }
    private void mix(SourceDataLine out){
        byte[] bytes=new byte[BLOCK*4];int quiet=0;
        try{
            while(true){
                synchronized(this){
                    if(voices.isEmpty()){if(++quiet>IDLE)break;}else quiet=0;
                    block(bytes);
                }
                if(out.write(bytes,0,bytes.length)<bytes.length)break;          // waits until there is room: this is the mixer's clock
            }
        }catch(RuntimeException broken){                                       // the device went away
        }finally{
            synchronized(this){if(line==out){line=null;voices.clear();}}
            try{out.stop();out.close();}catch(RuntimeException ignored){}
        }
    }
    /** the next ten milliseconds of all that sounds */
    synchronized void block(byte[] bytes){
        float[] sum=new float[bytes.length/2];
        for(Iterator<Voice> i=voices.iterator();i.hasNext();){
            Voice v=i.next();
            for(int k=0;k<sum.length;k+=2){
                if(v.at>=v.sound.length){if(!v.loop)break;v.at=0;}
                sum[k]+=v.sound[v.at++]*v.left;sum[k+1]+=v.sound[v.at++]*v.right;
            }
            if(v.at>=v.sound.length&&!v.loop)i.remove();
        }
        for(int k=0;k<sum.length;k++){int s=Math.round(Math.max(-1f,Math.min(1f,sum[k]))*32767);bytes[k*2]=(byte)s;bytes[k*2+1]=(byte)(s>>8);}
    }
    /** ends every sound of that name; "" ends them all */
    synchronized String stop(String name){voices.removeIf(v->name.isEmpty()||name.equals(v.name));return "1";}
    synchronized String count(String name){return Long.toString(voices.stream().filter(v->name.equals(v.name)).count());}
}
