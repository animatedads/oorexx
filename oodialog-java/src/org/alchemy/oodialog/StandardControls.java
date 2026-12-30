/*
 * ooDialog Java standard-control helpers. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import javax.swing.text.*;
import java.awt.*;
import java.util.*;
import java.util.function.BooleanSupplier;

final class StandardControls {
    // Switching the echo character does not replace the Swing document or lose selection.
    static final class EditField extends JPasswordField {
        EditField(String text,boolean masked){super(text);mask(masked?'*':0);}
        void mask(int c){setEchoChar((char)c);putClientProperty("JPasswordField.cutCopyAllowed",c==0);}
    }
    /** Native Swing checkbox in states 0/1, with a distinct mixed mark
     * over the native unchecked icon in state 2. */
    static final class TriCheck extends JCheckBox {
        private int checkState;
        private final Icon mixed=new Icon(){
            private Icon base(){return UIManager.getIcon("CheckBox.icon");}
            public int getIconWidth(){Icon i=base();return i==null?13:i.getIconWidth();}
            public int getIconHeight(){Icon i=base();return i==null?13:i.getIconHeight();}
            public void paintIcon(Component c,Graphics g,int x,int y){
                Icon i=base();if(i!=null)i.paintIcon(c,g,x,y);
                Graphics copy=g.create();
                try{
                    int w=getIconWidth(),h=getIconHeight();
                    Color ink=isEnabled()?getForeground():UIManager.getColor("CheckBox.disabledText");
                    if(ink==null)ink=isEnabled()?Color.BLACK:Color.GRAY;
                    copy.setColor(ink);
                    if(i==null)copy.drawRect(x,y,w-1,h-1);
                    int barW=Math.max(3,w/2),barH=Math.max(2,h/5);
                    copy.fillRect(x+(w-barW)/2,y+(h-barH)/2,barW,barH);
                }finally{copy.dispose();}
            }
        };
        TriCheck(String text){super(text);}
        void setCheckState(int state){
            int previous=checkState;checkState=state;
            setSelected(state==1);
            setIcon(state==2?mixed:null);
            setDisabledIcon(state==2?mixed:null);
            if(accessibleContext!=null&&(previous==2)!=(state==2))
                accessibleContext.firePropertyChange(javax.accessibility.AccessibleContext.ACCESSIBLE_STATE_PROPERTY,
                    previous==2?javax.accessibility.AccessibleState.INDETERMINATE:null,
                    state==2?javax.accessibility.AccessibleState.INDETERMINATE:null);
            repaint();
        }
        int getCheckState(){return checkState;}
        @Override public javax.accessibility.AccessibleContext getAccessibleContext(){
            if(accessibleContext==null)accessibleContext=new AccessibleJCheckBox(){
                @Override public javax.accessibility.AccessibleStateSet getAccessibleStateSet(){
                    var states=super.getAccessibleStateSet();
                    if(checkState==2)states.add(javax.accessibility.AccessibleState.INDETERMINATE);
                    return states;
                }
            };
            return accessibleContext;
        }
    }
    static final class Limit extends DocumentFilter {
        int maximum;String undo;boolean typing;
        final BooleanSupplier bypass;
        Limit(BooleanSupplier bypass){this.bypass=bypass;}
        @Override public void remove(FilterBypass fb,int offset,int length)throws BadLocationException{replace(fb,offset,length,null,null);}
        @Override public void insertString(FilterBypass fb,int offset,String text,AttributeSet attrs)throws BadLocationException{replace(fb,offset,0,text,attrs);}
        @Override public void replace(FilterBypass fb,int offset,int length,String text,AttributeSet attrs)throws BadLocationException{
            if(text!=null&&maximum>0&&!bypass.getAsBoolean()){
                int room=Math.max(0,maximum-(fb.getDocument().getLength()-length));
                if(text.length()>room){
                    int end=room;if(end>0&&Character.isHighSurrogate(text.charAt(end-1))&&Character.isLowSurrogate(text.charAt(end)))end--;
                    text=text.substring(0,end);
                }
            }
            if(!bypass.getAsBoolean()&&(length>0||text!=null&&!text.isEmpty())){
                boolean run=(length==0&&text!=null&&text.length()==1)||(length==1&&(text==null||text.isEmpty()));
                if(!run||!typing)undo=fb.getDocument().getText(0,fb.getDocument().getLength());typing=run;
            }
            fb.replace(offset,length,text,attrs);
        }
    }
    static JTextComponent edit(JComponent c){
        if(c instanceof JTextComponent t)return t;
        if(c instanceof JComboBox<?> b&&b.isEditable()&&b.getEditor().getEditorComponent() instanceof JTextComponent t)return t;
        return null;
    }
    static int lineOf(JTextComponent t,int offset){
        String text=t.getText();int at=offset<0?t.getSelectionStart():Math.min(offset,text.length()),line=0;
        for(int i=0;i<at;i++)if(text.charAt(i)=='\n')line++;
        return line;
    }
    static int lineStart(JTextComponent t,int line){
        if(line<0)line=lineOf(t,-1);String text=t.getText();int at=0;
        for(int n=0;n<line;n++){int end=text.indexOf('\n',at);if(end<0)return -1;at=end+1;}
        return at;
    }
    static int lineLen(JTextComponent t,int line){
        int at=lineStart(t,line);if(at<0)return 0;String text=t.getText();int end=text.indexOf('\n',at);return (end<0?text.length():end)-at;
    }
    static String tabbed(String text,int[] stops,FontMetrics fm){
        if(stops==null||!text.contains("\t"))return text;
        String[] parts=text.split("\t",-1);StringBuilder result=new StringBuilder();int last=stops.length==0?32:stops[stops.length-1];
        int step=Math.max(8,stops.length>1?last-stops[stops.length-2]:last);
        int space=Math.max(1,fm.charWidth('\u00a0'));
        for(int i=0;i<parts.length;i++){
            result.append(parts[i]);if(i==parts.length-1)break;
            int used=fm.stringWidth(result.toString()),stop=last;
            for(int t:stops)if(t>used){stop=t;break;}
            if(stop<=used)stop=used+step-Math.floorMod(used-stop,step);
            result.append("\u00a0".repeat(Math.min(32768,Math.max(1,Math.round((stop-used)/(float)space)))));
        }
        return result.toString();
    }
    static Insets padding(String text){
        String[] q=text.trim().split("\\s+");if(q.length<1||q.length>4)throw new IllegalArgumentException("padding");
        int t=nonnegative(q[0]),r=q.length>1?nonnegative(q[1]):t,b=q.length>2?nonnegative(q[2]):t,l=q.length>3?nonnegative(q[3]):r;
        return new Insets(t,l,b,r);
    }
    private static int nonnegative(String s){int n=Integer.parseInt(s);if(n<0)throw new IllegalArgumentException("negative padding");return n;}
    static Font cssFont(Font base,String family,String size,String weight){
        String name=family.isEmpty()?base.getName():family.split(",")[0].trim().replaceAll("^['\"]|['\"]$","");
        if(name.matches("(?i)MS Shell Dlg.*|MS Sans Serif|System|sans-serif"))name=Font.DIALOG;
        if(name.matches("(?i)monospace|Courier New|Consolas"))name=Font.MONOSPACED;
        float px=base.getSize2D();
        if(!size.isEmpty()){
            String val=size.toLowerCase(Locale.ROOT).trim();if(val.endsWith("pt"))px=Float.parseFloat(val.substring(0,val.length()-2))*96/72;
            else if(val.endsWith("px"))px=Float.parseFloat(val.substring(0,val.length()-2));else px=Float.parseFloat(val);
            if(!Float.isFinite(px)||px<=0)throw new IllegalArgumentException("font size");
        }
        int style=base.getStyle();if(!weight.isEmpty()){boolean bold=weight.equalsIgnoreCase("bold")||weight.equalsIgnoreCase("bolder")||weight.matches("[6-9]00");style=(style&Font.ITALIC)|(bold?Font.BOLD:Font.PLAIN);}
        return new Font(name,style,1).deriveFont(px);
    }
    static Color bgr(int n){return new Color(n&255,(n>>>8)&255,(n>>>16)&255);}
    static String scrollEdit(JComponent outer,JTextComponent t,int command,boolean caret){
        if(!(outer instanceof JScrollPane pane))return caret?"0":"65536";
        JViewport vp=pane.getViewport();Point p=vp.getViewPosition();int before=p.y,lh=Math.max(1,t.getFontMetrics(t.getFont()).getHeight());
        if(caret)p.y=Math.max(0,t.getHeight()-vp.getExtentSize().height);
        else p.y=Math.max(0,Math.min(Math.max(0,t.getHeight()-vp.getExtentSize().height),p.y+switch(command){case 0->-lh;case 1->lh;case 2->-vp.getExtentSize().height;case 3->vp.getExtentSize().height;default->0;}));
        vp.setViewPosition(p);return caret?"0":Integer.toString(65536+Math.round((vp.getViewPosition().y-before)/(float)lh));
    }
    private StandardControls(){}
}
