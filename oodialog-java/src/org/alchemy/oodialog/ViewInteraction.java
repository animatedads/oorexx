/*
 * ooDialog Java view interactions. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.event.*;
import java.util.List;
import java.util.function.*;
import static org.alchemy.oodialog.Views.SEP;

/** Shared EDT-only interaction services for the Wasm-compatible view protocol. */
final class ViewInteraction {
    static final class Editor {
        final Views.Notice note;
        final Timer delay;
        Runnable pending;
        JTextField field;
        JComponent host;
        IntSupplier item;
        Supplier<Rectangle> bounds;
        Editor(Views.Notice note){
            this.note=note;
            delay=new Timer(500,e->{Runnable r=pending;pending=null;if(r!=null)r.run();});
            delay.setRepeats(false);
        }
        void later(Runnable r){pending=r;delay.restart();}
        void stopDelay(){delay.stop();pending=null;}
        boolean begin(JComponent host,IntSupplier item,String text,Supplier<Rectangle> bounds){
            stopDelay();end(true,false);
            Rectangle rect=bounds.get();if(rect==null||item.getAsInt()<0)return false;
            this.host=host;this.item=item;this.bounds=bounds;
            host.scrollRectToVisible(rect);
            JTextField input=new JTextField(text);
            field=input;input.putClientProperty("oodialog.labelEditor",this);input.setFont(host.getFont());
            input.addActionListener(e->{if(field==input)end(true,false);});
            input.getInputMap(JComponent.WHEN_FOCUSED).put(KeyStroke.getKeyStroke(KeyEvent.VK_ESCAPE,0),"cancelLabel");
            input.getActionMap().put("cancelLabel",new AbstractAction(){public void actionPerformed(ActionEvent e){if(field==input)end(false,false);}});
            input.addFocusListener(new FocusAdapter(){public void focusLost(FocusEvent e){if(field==input&&!e.isTemporary())end(true,false);}});
            host.add(input);host.setComponentZOrder(input,0);reposition();
            note.send("BEGINEDIT",Integer.toString(item.getAsInt()));
            if(field==input){input.requestFocusInWindow();input.selectAll();}
            return true;
        }
        void reposition(){
            if(field==null)return;
            Rectangle r=bounds.get();
            if(r==null||item.getAsInt()<0){end(false,true);return;}
            field.setBounds(r.x,r.y,Math.max(60,r.width),Math.max(18,r.height));host.repaint();
        }
        boolean end(boolean ok,boolean silent){
            stopDelay();if(field==null)return false;
            JTextField old=field;JComponent base=host;int id=item.getAsInt();String text=old.getText();
            field=null;host=null;item=null;bounds=null;
            if(old.isFocusOwner())base.requestFocusInWindow();
            base.remove(old);base.repaint();
            if(!silent&&id>=0)note.send("ENDEDIT",id+SEP+(ok?"1":"0")+SEP+(ok?text:""));
            return true;
        }
        void dispose(){end(false,true);}
    }
    /** Delayed/coalesced visible-row requests. Only a paint answer releases a pending request. */
    static final class Draw {
        final Views.Notice note;final Supplier<String> visible;final Timer timer;
        boolean enabled,busy,again,disposed;Rectangle lastRect;
        Draw(Views.Notice note,Supplier<String> visible){
            this.note=note;this.visible=visible;timer=new Timer(30,e->send());timer.setRepeats(false);
        }
        void observe(JViewport viewport){viewport.addChangeListener(e->{Rectangle r=viewport.getViewRect();if(!r.equals(lastRect)){lastRect=r;request();}});}
        void enable(){enabled=true;request();}
        void request(){if(!enabled||disposed)return;if(busy){again=true;return;}if(!timer.isRunning())timer.start();}
        void send(){
            if(!enabled||disposed||busy)return;
            String rows=visible.get();if(rows.isEmpty())return;
            busy=true;note.send("CD",rows);
        }
        void answer(){busy=false;if(again){again=false;request();}}
        void dispose(){disposed=true;timer.stop();busy=false;again=false;}
    }
    record Paint(int column,Color fg,Color bg,Font font) {
        static Paint parse(int column,List<?> q,int start){
            String fg=q.get(start).toString(),bg=q.get(start+1).toString(),f=q.get(start+2).toString();
            return new Paint(column,fg.isEmpty()?null:Gdi.color(fg,null),bg.isEmpty()?null:Gdi.color(bg,null),f.isEmpty()?null:Gdi.font(f,null));
        }
        void apply(JLabel label,Color baseFg,Color baseBg,Font baseFont){
            label.setForeground(fg==null?baseFg:fg);label.setBackground(bg==null?baseBg:bg);label.setFont(font==null?baseFont:font);
        }
    }
    static void paint(JLabel label,List<Paint> paints,int column){
        Color fg=label.getForeground(),bg=label.getBackground();Font font=label.getFont();
        for(Paint p:paints)if(p.column()<0||p.column()==column)p.apply(label,fg,bg,font);
    }
    static final class Drag extends MouseAdapter {
        final JComponent host;final JScrollPane scroll;final Views.Notice note;final ToIntFunction<Point> hit;final Editor editor;
        Point start;int id,button;boolean sent;
        Drag(JComponent host,JScrollPane scroll,Views.Notice note,ToIntFunction<Point> hit,Editor editor){
            this.host=host;this.scroll=scroll;this.note=note;this.hit=hit;this.editor=editor;
            host.addMouseListener(this);host.addMouseMotionListener(this);
        }
        public void mousePressed(MouseEvent e){
            editor.stopDelay();start=null;
            if(editor.field!=null||(!SwingUtilities.isLeftMouseButton(e)&&!SwingUtilities.isRightMouseButton(e)))return;
            id=hit.applyAsInt(e.getPoint());if(id<0)return;
            button=e.getButton();start=e.getPoint();sent=false;
        }
        public void mouseDragged(MouseEvent e){
            if(start==null||sent)return;
            int mask=button==MouseEvent.BUTTON3?InputEvent.BUTTON3_DOWN_MASK:InputEvent.BUTTON1_DOWN_MASK;
            if((e.getModifiersEx()&mask)==0){start=null;return;}
            if(Math.abs(start.x-e.getX())<4&&Math.abs(start.y-e.getY())<4)return;
            sent=true;editor.stopDelay();
            Point p=SwingUtilities.convertPoint(host,start,scroll);
            note.send(button==MouseEvent.BUTTON3?"BEGINRDRAG":"BEGINDRAG",id+SEP+p.x+" "+p.y);
        }
        public void mouseReleased(MouseEvent e){start=null;}
    }
    static final class Scroll {
        final Timer timer;final Views.Notice note;Point previous;String last="";boolean disposed;
        Scroll(JScrollPane pane,Views.Notice note){
            this.note=note;previous=pane.getViewport().getViewPosition();
            timer=new Timer(150,e->note.send("ENDSCROLL",last));timer.setRepeats(false);
            pane.getViewport().addChangeListener(e->{
                if(disposed)return;Point now=pane.getViewport().getViewPosition();int x=now.x-previous.x,y=now.y-previous.y;previous=now;
                if(x==0&&y==0)return;
                last=x+SEP+Integer.toString(y);if(!timer.isRunning())note.send("BEGINSCROLL",last);timer.restart();
            });
        }
        void dispose(){disposed=true;timer.stop();}
    }
    private ViewInteraction(){}
}
