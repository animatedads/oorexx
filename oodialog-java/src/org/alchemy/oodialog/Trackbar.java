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
    private int frequency, start, end;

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
        configure(List.of(),0,0,0);
    }

    void configure(List<Integer> ticks,int frequency,int start,int end) {
        this.ticks=List.copyOf(ticks);
        this.frequency=frequency;
        this.start=start;
        this.end=end;
        setPaintTicks(!noTicks&&(autoTicks||frequency>0||!ticks.isEmpty()));
        repaint();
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
            int min=getMinimum(),max=getMaximum(),step=frequency>0?frequency:autoTicks?1:0;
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
