/*
 * ooDialog Java tool tips. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.util.*;
import java.util.List;

final class ToolTips {
    interface Event {void fire(String dialog,String kind,String id,String code,String extra);}
    record Id(String dialog,String id){}
    static final class Tool{
        final String key,host;String text;Rectangle rect;String item;
        Tool(String host,String item){this.key="item"+host;this.host=host;this.item=item;}
        Tool(Map<?,?> j){key=(String)j.get("key");host=Objects.toString(j.get("host"));text=(String)j.get("text");if(j.get("rect") instanceof List<?> r)rect=rect(r.stream().map(Object::toString).toArray(String[]::new));}
    }
    static final class Tip{
        final Map<String,Tool> tools=new LinkedHashMap<>();final Set<String> relay=new HashSet<>(),itemHosts=new HashSet<>();final Set<String> events=new HashSet<>();
        String title="",bg="",fg="";int delay=500,width=0;boolean active=true;Insets margin=new Insets(0,0,0,0);
    }
    final Map<Id,Tip> tips=new LinkedHashMap<>();final Event output;
    Id current;Tool tool;boolean shown;String body="";
    Component owner;Point screen=new Point();Popup popup;JPanel panel;
    javax.swing.Timer timer;
    ToolTips(Event output){this.output=output;}
    static Rectangle rect(String[] r){if(r.length!=4)throw new IllegalArgumentException("tool rect");int l=Integer.parseInt(r[0]),t=Integer.parseInt(r[1]);return new Rectangle(l,t,Integer.parseInt(r[2])-l,Integer.parseInt(r[3])-t);}
    void emit(String code,String extra){if(current!=null)output.fire(current.dialog,"TT",current.id,code,extra);}
    void clear(boolean notify){if(timer!=null)timer.stop();if(popup!=null){popup.hide();popup=null;}if(shown&&notify&&tips.containsKey(current)&&tips.get(current).events.contains("POP"))emit("POP",tool.key);shown=false;body="";current=null;tool=null;panel=null;owner=null;}
    void destroy(String dialog){if(current!=null&&current.dialog.equals(dialog))clear(false);tips.keySet().removeIf(k->k.dialog.equals(dialog));}
    void arm(){if(timer!=null)timer.stop();if(current==null)return;Id id=current;Tool selected=tool;Tip t=tips.get(id);
        timer=new javax.swing.Timer(t.delay,e->{if(!id.equals(current)||selected!=tool||!t.active)return;if(tool.item!=null)output.fire(current.dialog,"NOTIFY",tool.host,"GETINFOTIP",tool.item);else if(tool.text==null)emit("NEEDTEXT",tool.key);else display(tool.text);});timer.setRepeats(false);timer.start();}
    void move(String dialog,String host,Component owner,Point local,Point absolute,String item){
        Id id=null;Tool candidate=null;
        for(var entry:tips.entrySet()){
            if(!entry.getKey().dialog.equals(dialog)||!entry.getValue().active)continue;
            for(Tool x:entry.getValue().tools.values())if(x.host.equals(host)&&(x.rect==null||x.rect.contains(local))){id=entry.getKey();candidate=x;break;}
            if(candidate==null&&item!=null&&entry.getValue().itemHosts.contains(host)){
                id=entry.getKey();candidate=Objects.equals(current,id)&&tool!=null&&Objects.equals(tool.item,item)?tool:new Tool(host,item);
            }
            if(candidate!=null)break;
        }
        screen=new Point(absolute);
        if(candidate==null){clear(true);return;}
        if(!Objects.equals(id,current)||candidate!=tool){clear(true);current=id;tool=candidate;this.owner=owner;arm();}
        Tip t=tips.get(id);if(t.relay.contains(host))emit("RELAY",tool.key+Views.SEP+local.x+Views.SEP+local.y);
    }
    JPanel content(Tip t,String text){
        Color bg=Gdi.color(t.bg,new Color(255,255,225)),fg=Gdi.color(t.fg,Color.BLACK);
        JPanel p=new JPanel(new BorderLayout(0,2));p.setBackground(bg);p.setBorder(BorderFactory.createCompoundBorder(BorderFactory.createLineBorder(Color.GRAY),BorderFactory.createEmptyBorder(8+t.margin.top,4+t.margin.left,8+t.margin.bottom,4+t.margin.right)));
        if(!t.title.isEmpty()){JLabel title=new JLabel(t.title);title.setForeground(fg);title.setFont(title.getFont().deriveFont(Font.BOLD));p.add(title,BorderLayout.NORTH);}
        JTextArea area=new JTextArea(text);area.setFont(UIManager.getFont("Label.font"));area.setEditable(false);area.setOpaque(false);area.setForeground(fg);
        if(t.width>0){area.setLineWrap(true);area.setWrapStyleWord(true);area.setColumns(Math.max(1,t.width/Math.max(1,area.getFontMetrics(area.getFont()).charWidth('m'))));area.setSize(t.width,Integer.MAX_VALUE/64);}
        p.add(area);return p;
    }
    void display(String text){
        if(current==null||text.isEmpty()||!tips.get(current).active)return;
        Tip t=tips.get(current);if(popup!=null){popup.hide();popup=null;}panel=content(t,text);body=text;
        if(owner!=null&&owner.isShowing()&&!GraphicsEnvironment.isHeadless())showPopup(screen.x+12,screen.y+20);
        shown=true;if(t.events.contains("SHOW"))emit("SHOW",tool.key);
    }
    void showPopup(int x,int y){
        if(popup!=null)popup.hide();Dimension size=panel.getPreferredSize();GraphicsConfiguration gc=owner.getGraphicsConfiguration();
        if(gc!=null){Rectangle r=gc.getBounds();x=Math.max(r.x,Math.min(x,r.x+r.width-size.width));y=Math.max(r.y,Math.min(y,r.y+r.height-size.height));}
        popup=PopupFactory.getSharedInstance().getPopup(owner,panel,x,y);popup.show();
    }
    String op(String dialog,String id,String name,String a,String b){
        Id key=new Id(dialog,id);Tip t=tips.computeIfAbsent(key,k->new Tip());Tool x=t.tools.get(a);
        switch(name){
            case "add":{Tool added=new Tool((Map<?,?>)ResizeRules.Json.read(a));if(key.equals(current)&&t.tools.get(added.key)==tool)clear(true);t.tools.remove(added.key);t.tools.put(added.key,added);return "1";}
            case "del":if(key.equals(current)&&x==tool)clear(true);t.tools.remove(a);return "1";
            case "text":if(x==null)return "0";x.text=b.equals(Views.SEP)?null:b;return "1";
            case "tree":t.itemHosts.add(a);return "1";
            case "relay":if(b.equals("1"))t.relay.add(a);else t.relay.remove(a);return "1";
            case "count":return ""+t.tools.size();
            case "delay":t.delay=Math.max(0,Views.n(a));return "1";
            case "maxWidth":int old=t.width;t.width=Views.n(a);return ""+(old==0?-1:old);
            case "title":t.title=a;return "1";
            case "active":t.active=a.equals("1");if(!t.active&&key.equals(current))clear(true);return "1";
            case "events":t.events.clear();t.events.addAll(Arrays.asList(a.split(" +")));return "1";
            case "show":if(key.equals(current))display(a);return "1";
            case "pos":if(key.equals(current)&&shown&&owner!=null&&owner.isShowing())showPopup(Views.n(a),Views.n(b));return "1";
            case "pop":if(key.equals(current)){Id save=current;Tool selected=tool;Component c=owner;clear(true);current=save;tool=selected;owner=c;arm();}return "1";
            case "shown":return shown&&key.equals(current)?tool.key+Views.SEP+t.title+body:"";
            case "colors":t.bg=a;t.fg=b;return "1";
            case "margin":String[] r=a.split(" +");if(r.length!=4)throw new IllegalArgumentException("tooltip margins");t.margin=new Insets(Views.n(r[1]),Views.n(r[0]),Views.n(r[3]),Views.n(r[2]));return "1";
            case "toolRect":if(x==null)return "0";x.rect=rect(b.split(" +"));return "1";
            case "measure":Dimension d=content(t,a).getPreferredSize();return d.width+" "+d.height;
            default:throw Views.missing("tip."+name);
        }
    }
}
