/*
 * ooDialog Java ReBar. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;
import javax.swing.*;
import java.awt.*;
import java.awt.event.*;
import java.util.*;
import java.util.List;
import java.util.function.Function;

final class Rebar extends CommonControls.Control {
    final JPanel owner;final Function<String,JComponent> find;final Views.Notice note;long lastHit;
    final boolean fixedOrder;
    private Band dragBand,dropBand;private Point dragStart;private boolean dragging;
    final List<Band> bands=new ArrayList<>();
    final Map<JComponent,Rectangle> originals=new IdentityHashMap<>();
    final Set<JComponent> attached=Collections.newSetFromMap(new IdentityHashMap<>());
    static final class Band{
        int id,child,cx;String text="",fg="",bg="";Set<String> style=new LinkedHashSet<>();
        JPanel box;JLabel grip,title;JComponent control;
        Band patch(Map<?,?> j){
            Band out=new Band();out.id=j.containsKey("id")?(Integer)j.get("id"):id;out.child=j.containsKey("child")?(Integer)j.get("child"):child;out.cx=j.containsKey("cx")?(Integer)j.get("cx"):cx;
            out.text=j.containsKey("text")?Objects.toString(j.get("text"),""):text;out.fg=j.containsKey("fg")?Objects.toString(j.get("fg"),""):fg;out.bg=j.containsKey("bg")?Objects.toString(j.get("bg"),""):bg;
            out.style=j.containsKey("style")?CommonControls.Toolbar.words(Objects.toString(j.get("style"),"")):new LinkedHashSet<>(style);return out;
        }
        String wire(){return "{\"id\":"+id+",\"text\":"+quote(text)+",\"style\":"+quote(String.join(" ",style))+",\"child\":"+child+",\"cx\":"+cx+",\"fg\":"+quote(fg)+",\"bg\":"+quote(bg)+"}";}
    }
    static String quote(String text){StringBuilder o=new StringBuilder("\"");for(char c:text.toCharArray()){switch(c){case '\\'->o.append("\\\\");case '"'->o.append("\\\"");case '\n'->o.append("\\n");case '\r'->o.append("\\r");case '\t'->o.append("\\t");default->{if(c<32)o.append(String.format("\\u%04x",(int)c));else o.append(c);}}}return o.append('"').toString();}
    Rebar(JPanel owner,Function<String,JComponent> find,Views.Notice note,String opts){super(null);this.owner=owner;this.find=find;this.note=note;fixedOrder=CommonControls.Toolbar.words(opts).contains("FIXEDORDER");wire(this,false);}
    void wire(Component c,boolean grip){
        if(c instanceof JComponent jc&&jc.getClientProperty("ood.rebar.wire")==this)return;
        if(c instanceof JComponent jc)jc.putClientProperty("ood.rebar.wire",this);
        MouseAdapter listener=new MouseAdapter(){
            public void mouseMoved(MouseEvent e){
                if(!SwingUtilities.isDescendingFrom(c,Rebar.this)&&c!=Rebar.this)return;
                long now=System.nanoTime();if(now-lastHit<50_000_000L)return;lastHit=now;
                Point p=SwingUtilities.convertPoint(c,e.getPoint(),Rebar.this);int index=0;
                for(int i=0;i<bands.size();i++)if(bands.get(i).box.isVisible()&&bands.get(i).box.getBounds().contains(p)){index=i+1;break;}
                note.send("NCHITTEST",index+Views.SEP+p.x+" "+p.y);
            }
            public void mouseDragged(MouseEvent e){
                mouseMoved(e);
                if(dragBand==null||c!=dragBand.grip||fixedOrder)return;
                Point p=SwingUtilities.convertPoint(c,e.getPoint(),Rebar.this);
                if(!dragging&&dragStart.distance(p)>=5)dragging=true;
                if(dragging){dropBand=dropTarget(p);repaint();}
            }
            public void mousePressed(MouseEvent e){
                if(!grip||!isEnabled()||!SwingUtilities.isLeftMouseButton(e))return;
                for(Band b:bands)if(b.grip==c&&b.box.isVisible()){
                    clearDrag();dragBand=b;dragStart=SwingUtilities.convertPoint(c,e.getPoint(),Rebar.this);break;
                }
            }
            public void mouseReleased(MouseEvent e){
                if(dragBand==null||c!=dragBand.grip||!SwingUtilities.isLeftMouseButton(e))return;
                Band source=dragBand,target=dragging?dropTarget(SwingUtilities.convertPoint(c,e.getPoint(),Rebar.this)):null;
                clearDrag();
                if(target!=null&&source!=target&&!fixedOrder){moveWithinRow(source,target);doLayout();revalidate();repaint();}
                else repaint();
                note.send("RELEASED","");
            }
        };
        c.addMouseListener(listener);c.addMouseMotionListener(listener);
        if(c instanceof Container p)for(Component child:p.getComponents())wire(child,false);
    }
    void clearDrag(){dragBand=null;dropBand=null;dragStart=null;dragging=false;}
    // Keep each row's BREAK and hidden slots in place; only the visible order
    // within the source row changes. No reparenting occurs until mouse-up.
    private Band dropTarget(Point p){
        if(dragBand==null||!contains(p))return null;
        for(List<Band> row:rows())if(row.contains(dragBand)){
            for(Band b:row)if(b.box.getBounds().contains(p))return b;
            break;
        }
        return null;
    }
    private void moveWithinRow(Band source,Band target){
        for(List<Band> row:rows())if(row.contains(source)&&row.contains(target)){
            List<Integer> slots=new ArrayList<>();List<Boolean> breaks=new ArrayList<>();
            for(Band b:row){slots.add(bands.indexOf(b));breaks.add(b.style.contains("BREAK"));}
            int from=row.indexOf(source),to=row.indexOf(target);row.remove(from);row.add(to,source);
            for(int i=0;i<row.size();i++){
                Band b=row.get(i);if(breaks.get(i))b.style.add("BREAK");else b.style.remove("BREAK");
                bands.set(slots.get(i),b);
            }
            return;
        }
    }
    @Override protected void paintChildren(Graphics g){
        super.paintChildren(g);
        if(dropBand!=null&&dropBand!=dragBand&&dropBand.box.isVisible()){
            Rectangle r=dropBand.box.getBounds();Graphics2D copy=(Graphics2D)g.create();
            Color accent=UIManager.getColor("List.selectionBackground");
            copy.setColor(accent==null?Color.BLUE:accent);copy.setStroke(new BasicStroke(2));
            copy.drawRect(r.x+1,r.y+1,Math.max(0,r.width-3),Math.max(0,r.height-3));copy.dispose();
        }
    }
    boolean validChild(Band band,Band replacing){
        if(band.child==0)return true;JComponent c=find.apply(""+band.child);
        if(c==null||c==this||SwingUtilities.isDescendingFrom(this,c)||c instanceof Rebar)return false;
        if(c.getParent()!=owner&&!attached.contains(c))return false;
        return bands.stream().noneMatch(b->b!=replacing&&b.child==band.child);
    }
    void release(JComponent c){Rectangle r=originals.remove(c);Gdi.Panel.adopt(owner,c);if(r!=null)c.setBounds(r);c.setVisible(false);attached.remove(c);}
    void render(){
        clearDrag();
        Set<JComponent> desired=Collections.newSetFromMap(new IdentityHashMap<>());
        for(Band b:bands)if(b.child!=0){JComponent c=find.apply(""+b.child);if(c!=null)desired.add(c);}
        for(JComponent c:new ArrayList<>(attached))if(!desired.contains(c))release(c);
        removeAll();
        for(Band b:bands){
            b.box=new Gdi.Panel();b.box.setLayout(new BorderLayout(3,0));b.box.setBorder(BorderFactory.createEtchedBorder());b.grip=null;b.title=null;
            if(!b.bg.isEmpty())b.box.setBackground(Gdi.color(b.bg,getBackground()));
            JPanel labels=new JPanel(new FlowLayout(FlowLayout.LEFT,2,0));labels.setOpaque(false);
            if(!b.style.contains("NOGRIPPER")){b.grip=new JLabel("⋮");if(!fixedOrder)b.grip.setCursor(Cursor.getPredefinedCursor(Cursor.MOVE_CURSOR));labels.add(b.grip);}
            if(!b.text.isEmpty()&&!b.style.contains("HIDETITLE")){b.title=new JLabel(b.text);if(!b.fg.isEmpty())b.title.setForeground(Gdi.color(b.fg,getForeground()));labels.add(b.title);}
            b.box.add(labels,BorderLayout.WEST);
            b.control=b.child==0?null:find.apply(""+b.child);
            if(b.control!=null){if(attached.add(b.control))originals.put(b.control,b.control.getBounds());Gdi.Panel.adopt(b.box,b.control);b.control.setVisible(!b.style.contains("HIDDEN"));}
            b.box.setVisible(!b.style.contains("HIDDEN"));add(b.box);if(b.grip!=null)wire(b.grip,true);wire(b.box,false);
        }doLayout();revalidate();repaint();
    }
    List<List<Band>> rows(){
        List<List<Band>> rows=new ArrayList<>();List<Band> row=new ArrayList<>();
        for(Band b:bands){if(b.style.contains("HIDDEN"))continue;if(b.style.contains("BREAK")&&!row.isEmpty()){rows.add(row);row=new ArrayList<>();}row.add(b);}
        if(!row.isEmpty())rows.add(row);return rows;
    }
    int rowHeight(List<Band> row){int h=24;for(Band b:row){if(b.control!=null)h=Math.max(h,b.control.getPreferredSize().height+4);}return h;}
    @Override public Dimension getPreferredSize(){return new Dimension(Math.max(1,owner.getWidth()),Math.max(24,rows().stream().mapToInt(this::rowHeight).sum()));}
    @Override public void doLayout(){
        int y=0;for(List<Band> row:rows()){
            int fixed=0,flex=0;for(Band b:row)if(b.cx>0)fixed+=b.cx;else flex++;
            int free=Math.max(0,getWidth()-fixed),h=rowHeight(row),x=0;
            for(Band b:row){int w=b.cx>0?b.cx:flex==0?0:free/flex;if(b.cx<=0){free-=w;flex--;}b.box.setBounds(x,y,w,h);b.box.doLayout();for(Component c:b.box.getComponents())if(c instanceof Container p)p.doLayout();x+=w;}y+=h;
        }
    }
    public String op(String name,String a,String b,String z){
        int i=Set.of("colors","height","rows","count").contains(name)?0:Views.n(a);Band band=i>=0&&i<bands.size()?bands.get(i):null;
        switch(name){
            case "insert":{Band v=new Band().patch((Map<?,?>)ResizeRules.Json.read(b));if(!validChild(v,null))return "0";bands.add(i<0||i>=bands.size()?bands.size():i,v);break;}
            case "del":if(band==null)return "0";bands.remove(i);break;
            case "set":{if(band==null)return "0";Band v=band.patch((Map<?,?>)ResizeRules.Json.read(b));if(!validChild(v,band))return "0";bands.set(i,v);break;}
            case "get":return band==null?"":band.wire();
            case "count":return ""+bands.size();case "indexOf":for(int k=0;k<bands.size();k++)if(bands.get(k).id==i)return ""+k;return "-1";
            case "move":int to=Views.n(b);if(band==null||to<0||to>=bands.size())return "0";bands.remove(i);bands.add(to,band);break;
            case "show":if(band==null)return "0";if(b.equals("1"))band.style.remove("HIDDEN");else band.style.add("HIDDEN");break;
            case "height":return ""+getHeight();case "rows":return ""+rows().size();
            case "rect":return band==null||!band.box.isVisible()?"":CommonControls.rect(band.box.getBounds());
            case "hit":{Point p=new Point(i,Views.n(b));for(int k=0;k<bands.size();k++){Band v=bands.get(k);if(!v.box.isVisible()||!v.box.getBounds().contains(p))continue;
                for(JLabel label:new JLabel[]{v.grip,v.title})if(label!=null&&SwingUtilities.convertRectangle(label.getParent(),label.getBounds(),this).contains(p))return k+" "+(label==v.grip?"GRABBER":"CAPTION");return k+" CLIENT";}return "-1 NOWHERE";}
            case "colors":if(!a.isEmpty())setBackground(Gdi.color(a,getBackground()));if(!b.isEmpty())setForeground(Gdi.color(b,getForeground()));return "1";
            default:throw Views.missing("rb."+name);
        }render();return "1";
    }
}
