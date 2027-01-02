/*
 * ooDialog for ooRexx/java. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (see ../LICENSE, distributed with this port).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import javax.swing.plaf.basic.BasicSliderUI;
import java.awt.*;
import java.util.List;

/** Swing slider with independent selection and arbitrary (not just evenly spaced) ticks. */
final class Trackbar extends JSlider {
    private final boolean noTicks, autoTicks, selectionRange;
    private final boolean opposite, both;
    private List<Integer> ticks=List.of();
    private int frequency=1, start, end;

    Trackbar(int orientation,String opts) {
        super(orientation,0,100,0);
        List<String> styles=List.of(opts.toUpperCase(java.util.Locale.ROOT).split("\\s+"));
        noTicks=styles.contains("NOTICKS");
        autoTicks=styles.contains("AUTOTICKS");
        selectionRange=styles.contains("ENABLESELRANGE");
        both=styles.contains("BOTH");
        opposite=styles.contains(orientation==HORIZONTAL?"TOP":"LEFT");
        setInverted(orientation==VERTICAL);                       // dev34: the low end at the top, as Windows'
        setUI(new TrackUI(this));
        configure(List.of(),1,0,0);
    }

    void configure(List<Integer> ticks,int frequency,int start,int end) {
        this.ticks=List.copyOf(ticks);
        this.frequency=frequency;
        this.start=start;
        this.end=end;
        setPaintTicks(!noTicks);                                  // dev35: the two ends are always marked
        repaint();
    }

    /* dev35, as Windows has it (TBM_SETTICFREQ, TBM_GETNUMTICS, TBM_GETTIC; clarify chat, REQ-00019193): a frequency is of
       use only with AUTOTICKS, and is 1 until set; NOTICKS counts none; the count includes the two ends, TBM_GETTIC does not.
       Claude (Opus 5.6), 2 Jan 2027. */
    private boolean cleared;
    int step(){return autoTicks&&!cleared?frequency:0;}
    void cleared(boolean yes){cleared=yes;}
    /** the marks of AUTOTICKS between the ends; counted, not listed, for the range may be huge */
    private long automatic(){int step=step();return step>0&&getMaximum()>getMinimum()?((long)getMaximum()-getMinimum()-1)/step:0;}
    String count(List<Integer> set){return noTicks?"0":Long.toString(2+automatic()+set.size());}
    /** the mark with this index between the ends, in order; -1 if there is none */
    String tick(int index,List<Integer> set){
        long all=automatic();if(index<0||index>=all+set.size())return "-1";
        List<Integer> own=new java.util.ArrayList<>(set);java.util.Collections.sort(own);long step=step(),before=0;
        for(int i=0;i<own.size();i++){                              // where does the program's own mark i stand among all?
            before=step>0?Math.max(0,Math.min(all,((long)own.get(i)-getMinimum())/step)):0;
            if(before+i==index)return Integer.toString(own.get(i));
            if(before+i>index)return Long.toString(getMinimum()+step*(index-i+1L));
        }
        return Long.toString(getMinimum()+step*(index-own.size()+1L));
    }

    private final class TrackUI extends BasicSliderUI {
        TrackUI(JSlider slider){super(slider);}
        // Reserve room above/left of the native slider track as well as below/right.
        @Override protected void calculateTrackRect(){
            super.calculateTrackRect();
            if(slider.getPaintTicks()&&(opposite||both)){
                int offset=both?getTickLength()/2:getTickLength();
                if(slider.getOrientation()==HORIZONTAL)trackRect.y+=offset;
                else trackRect.x+=offset;
            }
        }
        @Override public void paintTrack(Graphics g){
            super.paintTrack(g);
            if(!selectionRange||end<=start||end<getMinimum()||start>getMaximum())return;
            int a=Math.max(start,getMinimum()),b=Math.min(end,getMaximum());
            if(a>=b)return;
            Color old=g.getColor();
            Color selected=UIManager.getColor("List.selectionBackground");
            g.setColor(selected==null?new Color(70,120,200):selected);
            if(slider.getOrientation()==HORIZONTAL){
                int x=xPositionForValue(a),y=xPositionForValue(b);
                g.fillRect(Math.min(x,y),trackRect.y+trackRect.height/2-2,Math.max(1,Math.abs(y-x)+1),4);
            }else{
                int x=yPositionForValue(a),y=yPositionForValue(b);
                g.fillRect(trackRect.x+trackRect.width/2-2,Math.min(x,y),4,Math.max(1,Math.abs(y-x)+1));
            }
            g.setColor(old);
        }
        void tick(Graphics g,int p){
            int gap=1,length=5;
            if(slider.getOrientation()==HORIZONTAL){
                if(!opposite||both){int y=trackRect.y+trackRect.height+gap;g.drawLine(p,y,p,y+length);}
                if(opposite||both){int y=trackRect.y-gap;g.drawLine(p,y,p,y-length);}
            }else{
                if(!opposite||both){int x=trackRect.x+trackRect.width+gap;g.drawLine(x,p,x+length,p);}
                if(opposite||both){int x=trackRect.x-gap;g.drawLine(x,p,x-length,p);}
            }
        }
        int position(int v){return slider.getOrientation()==HORIZONTAL?xPositionForValue(v):yPositionForValue(v);}
        @Override public void paintTicks(Graphics g){
            if(noTicks)return;
            Color old=g.getColor();Color color=UIManager.getColor("Slider.foreground");
            g.setColor(color==null?slider.getForeground():color);
            int min=getMinimum(),max=getMaximum(),step=step();
            int first=position(min),last=position(max);
            tick(g,first);tick(g,last);
            // Bound automatic tick painting by screen pixels, not the numeric range.
            if(step>0){
                long count=((long)max-min)/step;
                if(count>Math.abs(last-first)){
                    for(int p=Math.min(first,last);p<=Math.max(first,last);p++)tick(g,p);
                }else{
                    for(long v=(long)min+step;v<max;v+=step)tick(g,position((int)v));
                }
            }
            for(int v:ticks)if(v>=min&&v<=max)tick(g,position(v));
            g.setColor(old);
        }
    }
}
